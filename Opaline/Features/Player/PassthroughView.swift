import UIKit

/// A container that only its subviews can be touched in. The player's
/// controls layer is one: a touch between its buttons goes on to what lies
/// under it (the chat, which can then be scrolled while the controls show).
final class PassthroughView: UIView {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        return hit === self ? nil : hit
    }
}
