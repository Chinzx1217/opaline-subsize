import Foundation

// MARK: - A chat that is live: asking, waiting, asking again

extension LiveChatController {
    /// Whatever the server says, never poll faster than once a second or
    /// slower than once every ten.
    private static let waitRange: ClosedRange<Double> = 1...10
    /// A request without an answer for this long is given up: the network
    /// changed under it, and its own time limit is far longer.
    private static let stallLimit: TimeInterval = 25
    /// The lookup is tried again this often when it fails outright.
    private static let lookupRetries = 2

    /// How long to wait after this many failures in a row: 2, 4, 8, 16
    /// and from then on 30 seconds.
    static func retryDelay(after failures: Int) -> Double {
        failures >= 5 ? 30 : pow(2, Double(max(1, failures)))
    }

    /// A lookup that fails (no network, a server error) says nothing about
    /// the video having a chat, so it is tried again; only an answer
    /// without a chat settles it.
    func lookUp(videoId: String, attempt: Int, found: @escaping (Bool) -> Void) {
        reader.fetchLiveChatStart(videoId: videoId) { [weak self] result in
            guard let self, self.videoId == videoId else {
                return
            }
            switch result {
            case .success(let lookup):
                self.adopt(lookup.start)
                found(lookup.start != nil)
            case .failure where attempt < Self.lookupRetries:
                let delay = 6 * Double(attempt + 1)
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                    guard let self, self.videoId == videoId else {
                        return
                    }
                    self.lookUp(videoId: videoId, attempt: attempt + 1, found: found)
                }
            case .failure:
                found(false)
            }
        }
    }

    /// Whatever is on its way no longer counts, and nothing is due.
    func cancelRequests() {
        generation += 1
        isFetching = false
        askedAt = nil
        pollWork?.cancel()
        pollWork = nil
    }

    /// Whether the chat can be seen right now, as the page says on its
    /// ticks. While it cannot, nothing is asked for.
    func setShown(_ shown: Bool) {
        guard shown != isShown else {
            return
        }
        isShown = shown
        resumeOrRest()
    }

    func setInBackground(_ away: Bool) {
        isInBackground = away
        resumeOrRest()
    }

    /// A replay picks up by itself on its next tick.
    private func resumeOrRest() {
        guard isRunning else {
            return
        }
        if !isShown || isInBackground {
            cancelRequests()
        } else if !isReplay {
            poll()
        }
    }

    /// One request at a time: a second chain can never start beside the
    /// first, and an answer that was given up on is not listened to.
    func poll() {
        pollWork?.cancel()
        pollWork = nil
        guard isRunning, isShown, !isInBackground, !isReplay, askedAt == nil,
              let token = continuation ?? startToken
        else {
            return
        }
        let run = generation
        askedAt = Date()
        reader.fetchLiveChat(continuation: token, replayOffset: nil) { [weak self] result in
            guard let self, self.generation == run else {
                return
            }
            self.askedAt = nil
            self.schedule(after: self.took(result, from: token))
        }
    }

    /// Runs on the player's ticks: a request that never came back, or a
    /// chain that broke, is started again.
    func watchPoll() {
        if let askedAt, Date().timeIntervalSince(askedAt) > Self.stallLimit {
            cancelRequests()
            failures += 1
        }
        if askedAt == nil, pollWork == nil {
            poll()
        }
    }

    /// Shows a page and says how long to wait for the next one.
    private func took(_ result: Result<LiveChatPage, Error>, from token: String) -> Double {
        guard case .success(let page) = result else {
            return failed()
        }
        failures = 0
        show(page.messages)
        continuation = page.continuation ?? token
        let isEnd = page.continuation == nil
        quietPages = page.messages.isEmpty || isEnd ? quietPages + 1 : 0
        if isEnd {
            // The stream is over, or the page came without its way on.
            return min(30, 10 + 5 * Double(quietPages))
        }
        let range = Self.waitRange
        let wait = min(max(page.wait, range.lowerBound), range.upperBound)
        // A chat nobody writes in is asked a little less often.
        return min(range.upperBound, wait + Double(min(quietPages, 5)))
    }

    /// Slower each time. A continuation can go stale: after three failures
    /// the chat's first one is used again, and after six the chat is
    /// looked up anew.
    private func failed() -> Double {
        failures += 1
        if failures.isMultiple(of: 3) {
            continuation = startToken
        }
        if failures == 6 || failures.isMultiple(of: 24) {
            refreshStart()
        }
        return Self.retryDelay(after: failures)
    }

    private func refreshStart() {
        guard let videoId, !isRefreshingStart else {
            return
        }
        isRefreshingStart = true
        reader.fetchLiveChatStart(videoId: videoId) { [weak self] result in
            guard let self, self.videoId == videoId else {
                return
            }
            self.isRefreshingStart = false
            if case .success(let lookup) = result,
               let start = lookup.start, start.isReplay == self.isReplay {
                self.adopt(token: start.continuation)
            }
        }
    }

    private func schedule(after wait: Double) {
        pollWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.poll()
        }
        pollWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + wait, execute: work)
    }
}
