import Foundation

/// Feeds the chat overlay of one video while it is switched on. A stream
/// that is live is polled at the pace the server asks for; the replay of a
/// finished one is read a little ahead of the player and shown as the
/// video reaches each message.
final class LiveChatController {
    /// Whatever the server says, never poll faster than once a second or
    /// slower than once every ten.
    private static let waitRange: ClosedRange<Double> = 1...10
    /// A replay is read again once less than this many seconds of it are
    /// waiting to be shown.
    private static let replayLead: Double = 12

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

    /// Runs with the player's progress: shows what a replay has reached
    /// and reads on. Does nothing for a stream that is live.
    func tick(position: Double) {
        guard isRunning, isReplay, position.isFinite else {
            return
        }
        let jumped = lastPosition < 0
            || position < lastPosition - 1.5
            || position > lastPosition + 6
        lastPosition = position
        if jumped {
            restartReplay()
        }
        showDue(at: position)
        let lastRead = pending.last?.offset
        let ahead = (lastRead ?? position) - position
        guard ahead < Self.replayLead, !isFetching, Date() >= nextFetch,
              let token = continuation
        else {
            return
        }
        // Past the first page YouTube wants the point reading has reached.
        fetchReplay(token, from: lastRead.map { max(position, $0 - 5) } ?? position)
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

    // MARK: - Replay

    /// The player went somewhere else: what was read belongs to the old
    /// place, and reading starts again from the chat's first continuation.
    private func restartReplay() {
        generation += 1
        isFetching = false
        nextFetch = .distantPast
        pending = []
        seen = []
        continuation = startToken
        overlay.clear()
    }

    private func showDue(at position: Double) {
        let due = pending.prefix { ($0.offset ?? 0) <= position }
        guard !due.isEmpty else {
            return
        }
        pending.removeFirst(due.count)
        overlay.append(Array(due))
    }

    private func fetchReplay(_ token: String, from offset: Double) {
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
            self.nextFetch = Date().addingTimeInterval(1.5)
            self.pending.append(contentsOf: self.unseen(page.messages))
            // The last page names no next one: the replay is over.
            self.continuation = page.continuation
        }
    }
}
