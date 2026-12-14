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
        let shown = Array(due.suffix(due.count > 20 ? 10 : 3))
        overlay.append(shown)
        docked.append(shown)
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
