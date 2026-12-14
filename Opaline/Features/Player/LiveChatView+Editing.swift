import UIKit

// MARK: - One message changed, went, or was pressed and held

extension LiveChatView {
    /// The panel on the page only: over the picture a long press belongs
    /// to the player (hold for speed).
    func setupHold() {
        guard isDocked else {
            return
        }
        let hold = UILongPressGestureRecognizer(target: self, action: #selector(held(_:)))
        scroll.addGestureRecognizer(hold)
    }

    /// The same message again, more complete: its row is drawn anew.
    func update(_ message: LiveChatMessage) {
        guard let index = messages.firstIndex(where: { $0.id == message.id }) else {
            return
        }
        messages[index] = message
        guard isActive, index < rows.count else {
            return
        }
        let row = LiveChatRowView(message: message, look: look)
        rows[index].removeFromSuperview()
        rows[index] = row
        scroll.addSubview(row)
        layoutRows()
    }

    func remove(id: String) {
        guard let index = messages.firstIndex(where: { $0.id == id }) else {
            return
        }
        messages.remove(at: index)
        guard isActive, index < rows.count else {
            return
        }
        rows.remove(at: index).removeFromSuperview()
        applyPanel()
        layoutRows()
        updateLatestButton()
    }

    @objc
    private func held(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began else {
            return
        }
        let point = gesture.location(in: scroll)
        guard let index = rows.firstIndex(where: { $0.frame.contains(point) }),
              index < messages.count
        else {
            return
        }
        onHold?(messages[index])
    }
}
