import Foundation

/// Feeds the chat overlay of one video while it is switched on. A stream
/// that is live is polled at the pace the server asks for; the replay of a
/// finished one is read a little ahead of the player and shown as the
/// video reaches each message.
///
/// How YouTube answers for a replay (seen on real streams): the first
/// request, with the watch page's continuation and the player's position,
/// returns the messages leading up to that position. Each later request
/// names a position in a later whole second than the one before and gets
/// the chat from where the last page stopped to about five seconds past
/// that position — or, in a very busy chat, just the first fifty or so
/// messages from the position on. Asking for the same second again gets
/// an empty page with no way on.
final class LiveChatController {
    /// Whatever the server says, never poll faster than once a second or
    /// slower than once every ten.
    private static let waitRange: ClosedRange<Double> = 1...10
    /// A replay is read in steps of this many seconds of video, each asked
    /// for a little before the player gets there: short steps while the
    /// pages come back full, longer ones while they hold all there is.
    private static let replayStep = 2
    private static let quietStep = 4
    private static let fullPage = 40
    private static let replayLead: Double = 2
    /// The overlay is looked after this often, not on every 0.1 s tick.
    private static let upkeepInterval: Double = 0.3
    /// A replay that named no next page is asked again after this much
    /// video: it was the end of the chat, or a hiccup.
    private static let replayRetry: Double = 30

    let overlay = LiveChatOverlayView()
    /// The video the chat belongs to; set as soon as it is looked up.
    private(set) var videoId: String?
    /// Known once the watch page has named the chat.
    private(set) var hasChat = false
    /// The chat of a finished stream, replayed along with the video.
    private(set) var isReplay = false
    private var startToken: String?
    private var continuation: String?
    private var seen = Set<String>()
    private var pollWork: DispatchWorkItem?
    private var isRunning = false
    private let reader = InnertubeClient.liveChatReader
    /// Replay: read but not yet reached by the player, oldest first.
    private var pending: [LiveChatMessage] = []
    private var lastPosition: Double = -1
    private var isFetching = false
    private var nextFetch = Date.distantPast
    private var lastUpkeep = Date.distantPast
    /// Replay: the page that leads up to the player's position is due.
    private var needsFirstPage = true
    /// Replay: the whole second the next page starts at.
    private var nextOffset = 0
    private var retryPosition: Double = 0
    /// Goes up whenever what was asked for no longer matters.
    private var generation = 0

    /// The user's choice for this kind of chat, remembered: live chats and
    /// replays each keep their own.
    var isWanted: Bool {
        get { isReplay ? LiveChatOptions.isReplayOn : LiveChatOptions.isOn }
        set {
            if isReplay {
                LiveChatOptions.isReplayOn = newValue
            } else {
                LiveChatOptions.isOn = newValue
            }
        }
    }

    /// Looks the chat up; `found` runs on the main queue.
    func prepare(videoId: String, found: @escaping (Bool) -> Void) {
        reset()
        self.videoId = videoId
        reader.fetchLiveChatStart(videoId: videoId) { [weak self] start in
            guard let self, self.videoId == videoId else {
                return
            }
            self.startToken = start?.continuation
            self.continuation = start?.continuation
            self.isReplay = start?.isReplay == true
            self.hasChat = start != nil
            found(start != nil)
        }
    }

    func start() {
        guard hasChat, !isRunning else {
            return
        }
        isRunning = true
        overlay.isHidden = false
        if isReplay {
            // The next tick reads from wherever the player is.
            lastPosition = -1
        } else {
            poll()
        }
    }

    func stop() {
        isRunning = false
        generation += 1
        isFetching = false
        pollWork?.cancel()
        pollWork = nil
        overlay.isHidden = true
    }

    /// Another video: nothing of the old chat may survive.
    func reset() {
        stop()
        videoId = nil
        hasChat = false
        isReplay = false
        startToken = nil
        continuation = nil
        seen = []
        pending = []
        overlay.clear()
    }

    /// True a few times a second: the player's ticks come ten times as
    /// often, and nothing about a chat needs looking at that closely.
    func takesTick() -> Bool {
        let now = Date()
        guard now.timeIntervalSince(lastUpkeep) >= Self.upkeepInterval else {
            return false
        }
        lastUpkeep = now
        return true
    }

    /// Runs with the player's progress: shows what a replay has reached
    /// and reads on. Does nothing for a stream that is live.
    func tick(position: Double) {
        guard isRunning, isReplay, position.isFinite, position >= 0 else {
            return
        }
        let jumped = lastPosition < 0
            || position < lastPosition - 1.5
            || position > lastPosition + 6
        lastPosition = position
        if jumped {
            restartReplay(clearing: true)
        }
        showDue(at: position)
        guard !isFetching, Date() >= nextFetch else {
            return
        }
        readOn(at: position)
    }

    // MARK: - Live

    private func poll() {
        guard isRunning, !isReplay, let token = continuation else {
            return
        }
        let videoId = videoId
        reader.fetchLiveChat(continuation: token, replayOffset: nil) { [weak self] result in
            guard let self, self.isRunning, self.videoId == videoId else {
                return
            }
            var wait = 5.0
            if case .success(let page) = result {
                self.overlay.append(self.unseen(page.messages))
                self.continuation = page.continuation ?? token
                wait = page.wait
            }
            self.schedule(after: wait)
        }
    }

    private func schedule(after wait: Double) {
        let range = Self.waitRange
        let delay = min(max(wait, range.lowerBound), range.upperBound)
        let work = DispatchWorkItem { [weak self] in
            self?.poll()
        }
        pollWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func unseen(_ messages: [LiveChatMessage]) -> [LiveChatMessage] {
        if seen.count > 5_000 {
            seen = []
        }
        return messages.filter { seen.insert($0.id).inserted }
    }
}

// MARK: - Replay

private extension LiveChatController {
    /// A page cut off at its size limit holds the first fraction of a
    /// second of a very busy chat; spread over the step it stands for, the
    /// chat keeps moving instead of flashing by in bursts.
    static func paced(
        _ messages: [LiveChatMessage],
        from offset: Double
    ) -> [LiveChatMessage] {
        guard messages.count >= fullPage,
              let first = messages.first?.offset,
              let last = messages.last?.offset,
              last - first < 1
        else {
            return messages
        }
        let gap = Double(replayStep) / Double(messages.count)
        return messages.enumerated().map { index, message in
            var moved = message
            moved.offset = offset + gap * Double(index)
            return moved
        }
    }

    /// The player went somewhere else: what was read belongs to the old
    /// place, and reading starts again from the chat's first continuation.
    /// Without `clearing` only the reading starts again (after a page that
    /// named no next one); what is on screen stays.
    func restartReplay(clearing: Bool) {
        generation += 1
        isFetching = false
        nextFetch = .distantPast
        needsFirstPage = true
        continuation = startToken
        guard clearing else {
            return
        }
        pending = []
        seen = []
        overlay.clear()
    }

    /// A few at a time: a busy chat has more than anyone could read, and
    /// every row costs a picture.
    func showDue(at position: Double) {
        let due = pending.prefix { ($0.offset ?? 0) <= position }
        guard !due.isEmpty else {
            return
        }
        pending.removeFirst(due.count)
        overlay.append(Array(due.suffix(due.count > 20 ? 10 : 3)))
    }

    func readOn(at position: Double) {
        guard let token = continuation else {
            if position >= retryPosition {
                restartReplay(clearing: false)
            }
            return
        }
        if needsFirstPage {
            fetchReplay(token, offset: position, isFirst: true)
            return
        }
        guard position >= Double(nextOffset) - Self.replayLead else {
            return
        }
        // Fallen behind (a fast speed, a slow answer): skip to the player.
        if Double(nextOffset) < position {
            nextOffset = Int(position) + 1
        }
        fetchReplay(token, offset: Double(nextOffset), isFirst: false)
    }

    func fetchReplay(_ token: String, offset: Double, isFirst: Bool) {
        isFetching = true
        let run = generation
        reader.fetchLiveChat(continuation: token, replayOffset: offset) { [weak self] result in
            guard let self, self.generation == run else {
                return
            }
            self.isFetching = false
            guard case .success(let page) = result else {
                self.nextFetch = Date().addingTimeInterval(5)
                return
            }
            self.nextFetch = Date().addingTimeInterval(0.5)
            self.needsFirstPage = false
            let isFull = page.messages.count >= Self.fullPage
            self.nextOffset = Int(offset) + (isFull ? Self.replayStep : Self.quietStep)
            self.retryPosition = offset + Self.replayRetry
            self.continuation = page.continuation
            let fresh = self.unseen(page.messages)
            self.pending.append(contentsOf: isFirst ? fresh : Self.paced(fresh, from: offset))
        }
    }
}
