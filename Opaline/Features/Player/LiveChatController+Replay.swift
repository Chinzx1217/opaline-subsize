import Foundation

// MARK: - Replay

extension LiveChatController {
    /// A replay is read in steps of this many seconds of video, each asked
    /// for a little before the player gets there: short steps while the
    /// pages come back full, longer ones while they hold all there is.
    private static let replayStep = 2
    private static let quietStep = 4
    private static let fullPage = 40
    private static let replayLead: Double = 2
    /// A replay that named no next page is asked again after this much
    /// video: it was the end of the chat, or a hiccup.
    private static let replayRetry: Double = 30
    private static let replayStall: TimeInterval = 25
    private static let maxPending = 400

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
        seen.removeAll()
        clearViews()
    }

    /// A few at a time: a busy chat has more than anyone could read, and
    /// every row costs a picture.
    func showDue(at position: Double) {
        let due = pending.prefix { ($0.offset ?? 0) <= position }
        guard !due.isEmpty else {
            return
        }
        pending.removeFirst(due.count)
        present(Array(due.suffix(due.count > 20 ? 10 : 3)))
    }

    /// Runs on the player's ticks: a page that never came back is given
    /// up, so that the next one can be asked for.
    func watchReplay() {
        guard isFetching, let askedAt,
              Date().timeIntervalSince(askedAt) > Self.replayStall
        else {
            return
        }
        cancelRequests()
        failures += 1
        nextFetch = Date().addingTimeInterval(Self.retryDelay(after: failures))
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
        askedAt = Date()
        let run = generation
        reader.fetchLiveChat(continuation: token, replayOffset: offset) { [weak self] result in
            guard let self, self.generation == run else {
                return
            }
            self.isFetching = false
            self.askedAt = nil
            self.took(result, at: offset, isFirst: isFirst)
        }
    }

    private func took(_ result: Result<LiveChatPage, Error>, at offset: Double, isFirst: Bool) {
        guard case .success(let page) = result else {
            // Slower each time, as for a chat that is live.
            failures += 1
            nextFetch = Date().addingTimeInterval(Self.retryDelay(after: failures))
            return
        }
        failures = 0
        nextFetch = Date().addingTimeInterval(0.5)
        needsFirstPage = false
        let isFull = page.messages.count >= Self.fullPage
        nextOffset = Int(offset) + (isFull ? Self.replayStep : Self.quietStep)
        retryPosition = offset + Self.replayRetry
        continuation = page.continuation
        let fresh = unseen(page.messages)
        pending.append(contentsOf: isFirst ? fresh : Self.paced(fresh, from: offset))
        // A player far behind what was read (a long stall) must not let
        // the unread pile grow without end.
        let extra = pending.count - Self.maxPending
        if extra > 0 {
            pending.removeFirst(extra)
        }
    }
}
