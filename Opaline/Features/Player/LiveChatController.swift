import Foundation

/// Polls one live stream's chat while it is switched on, at the pace the
/// server asks for, and feeds the overlay.
final class LiveChatController {
    /// Whatever the server says, never poll faster than once a second or
    /// slower than once every ten.
    private static let waitRange: ClosedRange<Double> = 1...10

    let overlay = LiveChatOverlayView()
    /// The video the chat belongs to; set as soon as it is looked up.
    private(set) var videoId: String?
    /// Known once the watch page has named the chat.
    private(set) var hasChat = false
    private var continuation: String?
    private var seen = Set<String>()
    private var pollWork: DispatchWorkItem?
    private var isRunning = false
    private let reader = InnertubeClient.liveChatReader

    /// Looks the chat up; `found` runs on the main queue.
    func prepare(videoId: String, found: @escaping (Bool) -> Void) {
        reset()
        self.videoId = videoId
        reader.fetchLiveChatStart(videoId: videoId) { [weak self] start in
            guard let self, self.videoId == videoId else {
                return
            }
            self.continuation = start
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
        poll()
    }

    func stop() {
        isRunning = false
        pollWork?.cancel()
        pollWork = nil
        overlay.isHidden = true
    }

    /// Another video: nothing of the old chat may survive.
    func reset() {
        stop()
        videoId = nil
        hasChat = false
        continuation = nil
        seen = []
        overlay.clear()
    }

    private func poll() {
        guard isRunning, let token = continuation else {
            return
        }
        let videoId = videoId
        reader.fetchLiveChat(continuation: token) { [weak self] result in
            guard let self, self.isRunning, self.videoId == videoId else {
                return
            }
            var wait = 5.0
            if case .success(let page) = result {
                if self.seen.count > 5_000 {
                    self.seen = []
                }
                let fresh = page.messages.filter { self.seen.insert($0.id).inserted }
                self.overlay.append(fresh)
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
}
