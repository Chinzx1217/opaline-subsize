import Foundation

/// Feeds the chat of one video while it is switched on. A stream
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
    /// The overlay is looked after this often, not on every 0.1 s tick.
    private static let upkeepInterval: Double = 0.3
    /// Over the picture in fullscreen, and in the panel beside or under
    /// the video otherwise; `loadedPanel` is that panel once built.
    let overlay = LiveChatView(isDocked: false)
    let docked = LiveChatView(isDocked: true)
    var loadedPanel: PlayerSheetView?
    /// What the signed-in chat said about writing in it, once asked.
    var sendInfo: LiveChatSendInfo?
    var isAskingSendInfo = false
    /// The video the chat belongs to; set as soon as it is looked up.
    private(set) var videoId: String?
    /// Known once the watch page has named the chat.
    private(set) var hasChat = false
    /// The chat of a finished stream, replayed along with the video.
    private(set) var isReplay = false
    private(set) var startToken: String?
    /// The stream's channel, as the chat's own lookup found it.
    private(set) var channelId: String?
    var continuation: String?
    var seen = Set<String>()
    private var ownShown = Set<String>()
    private var pollWork: DispatchWorkItem?
    private var isRunning = false
    let reader = InnertubeClient.liveChatReader
    /// Replay: read but not yet reached by the player, oldest first.
    var pending: [LiveChatMessage] = []
    var lastPosition: Double = -1
    var isFetching = false
    var nextFetch = Date.distantPast
    private var lastUpkeep = Date.distantPast
    /// Replay: the page that leads up to the player's position is due.
    var needsFirstPage = true
    /// Replay: the whole second the next page starts at.
    var nextOffset = 0
    var retryPosition: Double = 0
    /// Goes up whenever what was asked for no longer matters.
    var generation = 0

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
            self.channelId = start?.channelId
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
    }

    /// Another video: nothing of the old chat may survive.
    func reset() {
        stop()
        videoId = nil
        hasChat = false
        isReplay = false
        startToken = nil
        channelId = nil
        continuation = nil
        seen = []
        pending = []
        sendInfo = nil
        isAskingSendInfo = false
        ownShown = []
        clearViews()
    }

    /// New messages, less the ones already shown: the chat's own pages,
    /// and the line YouTube hands back for a message just sent.
    func show(_ messages: [LiveChatMessage]) {
        // A line shown from the answer to sending it gives way to the
        // chat's own copy, which carries everything (picture, badges).
        for message in messages where ownShown.remove(message.id) != nil {
            overlay.update(message)
            docked.update(message)
        }
        let fresh = unseen(messages)
        overlay.append(fresh)
        docked.append(fresh)
    }

    /// The account's own message, as the answer to sending it gave it.
    func showOwn(_ messages: [LiveChatMessage]) {
        show(messages)
        ownShown.formUnion(messages.map(\.id))
    }

    func remove(id: String) {
        overlay.remove(id: id)
        docked.remove(id: id)
    }

    func clearViews() {
        overlay.clear()
        docked.clear()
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
                self.show(page.messages)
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

    func unseen(_ messages: [LiveChatMessage]) -> [LiveChatMessage] {
        if seen.count > 5_000 {
            seen = []
        }
        return messages.filter { seen.insert($0.id).inserted }
    }
}
