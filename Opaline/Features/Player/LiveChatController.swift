import UIKit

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
///
/// Nothing is asked for while the chat cannot be seen — switched off,
/// another panel in its place, the app in the background — and a request
/// that fails is tried again more and more slowly.
final class LiveChatController {
    /// The overlay is looked after this often, not on every 0.1 s tick.
    private static let upkeepInterval: Double = 0.3
    /// Over the picture in fullscreen, and in the panel beside or under
    /// the video otherwise; `loadedPanel` is that panel once built.
    let overlay = LiveChatView(isDocked: false)
    let docked = LiveChatView(isDocked: true)
    /// The other way to show it in fullscreen: flying across the picture.
    let danmaku = DanmakuView()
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
    var seen = LiveChatSeen()
    private var ownShown = Set<String>()
    var pollWork: DispatchWorkItem?
    private(set) var isRunning = false
    /// On screen, as far as the page knows; and whether the app itself is.
    var isShown = true
    var isInBackground = false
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
    /// Requests that failed one after the other, and pages in a row that
    /// brought nothing: both slow the asking down.
    var failures = 0
    var quietPages = 0
    /// When the request that is out was sent; nil while none is.
    var askedAt: Date?
    var isRefreshingStart = false
    private var observers: [NSObjectProtocol] = []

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

    init() {
        let center = NotificationCenter.default
        let away = UIApplication.didEnterBackgroundNotification
        let back = UIApplication.willEnterForegroundNotification
        observers = [
            center.addObserver(forName: away, object: nil, queue: .main) { [weak self] _ in
                self?.setInBackground(true)
            },
            center.addObserver(forName: back, object: nil, queue: .main) { [weak self] _ in
                self?.setInBackground(false)
            }
        ]
    }

    /// Looks the chat up; `found` runs on the main queue.
    func prepare(videoId: String, found: @escaping (Bool) -> Void) {
        reset()
        self.videoId = videoId
        lookUp(videoId: videoId, attempt: 0, found: found)
    }

    /// What the lookup found; nil for a video without a chat.
    func adopt(_ start: LiveChatStart?) {
        startToken = start?.continuation
        channelId = start?.channelId ?? channelId
        continuation = start?.continuation
        isReplay = start?.isReplay == true
        hasChat = start != nil
    }

    /// The same chat, named anew after its continuation stopped working.
    func adopt(token: String) {
        startToken = token
        continuation = token
    }

    func start() {
        guard hasChat, !isRunning else {
            return
        }
        isRunning = true
        isShown = true
        if isReplay {
            // The next tick reads from wherever the player is.
            lastPosition = -1
        } else {
            poll()
        }
    }

    func stop() {
        isRunning = false
        cancelRequests()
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
        seen.removeAll()
        pending = []
        sendInfo = nil
        isAskingSendInfo = false
        isRefreshingStart = false
        (failures, quietPages) = (0, 0)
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
        present(unseen(messages))
    }

    /// In the list that is in use, and flying by when that is the mode.
    func present(_ fresh: [LiveChatMessage]) {
        overlay.append(fresh)
        docked.append(fresh)
        danmaku.add(fresh)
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
        danmaku.clear()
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

    /// Runs with the player's progress, so only while the video plays:
    /// shows what a replay has reached and reads on, keeps the flying
    /// messages moving, and sees to it that a live chat is still asked.
    func tick(position: Double) {
        guard isRunning, isShown, !isInBackground, position.isFinite, position >= 0 else {
            return
        }
        let jumped = lastPosition < 0
            || position < lastPosition - 1.5
            || position > lastPosition + 6
        lastPosition = position
        guard isReplay else {
            if jumped {
                danmaku.clear()
            }
            danmaku.pulse()
            watchPoll()
            return
        }
        if jumped {
            restartReplay(clearing: true)
        }
        danmaku.pulse()
        showDue(at: position)
        watchReplay()
        guard !isFetching, Date() >= nextFetch else {
            return
        }
        readOn(at: position)
    }

    func unseen(_ messages: [LiveChatMessage]) -> [LiveChatMessage] {
        messages.filter { seen.note($0.id) }
    }

    deinit {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
    }
}
