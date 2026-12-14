import UIKit

/// The chat of a live stream, or the chat replay of a finished one, laid
/// over the side of the picture with the newest message at the bottom, as
/// in YouTube's own app. It takes no touches: the player's gestures keep
/// working through it. How it looks is chosen in Settings and followed at
/// once.
final class LiveChatOverlayView: UIView {
    private static let maxMessages = 40
    /// A burst longer than this only shows its newest messages: the rest
    /// would be gone before they could be read.
    private static let maxBurst = 12

    private var messages: [LiveChatMessage] = []
    private var rows: [LiveChatRowView] = []
    private var look = LiveChatLook.current
    private var signature = ""
    private var placed: [NSLayoutConstraint] = []
    private var topEdge: NSLayoutConstraint?
    private var bottomEdge: NSLayoutConstraint?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        clipsToBounds = true
        layer.cornerRadius = 12
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("Not implemented")
    }

    /// Rows are stacked upwards from the bottom edge; what no longer fits
    /// leaves at the top.
    override func layoutSubviews() {
        super.layoutSubviews()
        // A very small picture (Slide Over, a narrow split) has no room
        // for a chat beside what is being watched.
        let host = superview?.bounds.size ?? .zero
        let hasRoom = host.width >= 360 && host.height >= 170
        if (alpha > 0) != hasRoom {
            alpha = hasRoom ? 1 : 0
        }
        let hasPanel = look.style.hasPanel
        let margin: CGFloat = hasPanel ? 12 : 2
        let width = bounds.width - margin * 2
        let spacing = (look.style.rowSpacing * look.fontSize / 15).rounded()
        var bottom = bounds.height - (hasPanel ? 12 : 2)
        for row in rows.reversed() {
            guard bottom > 0, width > 0 else {
                row.isHidden = true
                continue
            }
            let height = row.height(for: width)
            row.frame = CGRect(x: margin, y: bottom - height, width: width, height: height)
            row.isHidden = false
            bottom -= height + spacing
        }
    }

    /// Puts the overlay on the picture, on the side and in the look
    /// chosen in Settings; called again on the player's ticks, so it
    /// follows a rebuilt player and a changed setting.
    func place(in playerView: VideoPlayerView) {
        if superview !== playerView {
            removeFromSuperview()
            translatesAutoresizingMaskIntoConstraints = false
            playerView.insertSubview(self, belowSubview: playerView.controlsView)
            placed = []
        }
        let current = LiveChatOptions.signature
        if signature != current || placed.isEmpty {
            signature = current
            NSLayoutConstraint.deactivate(placed)
            placed = placement(in: playerView)
            NSLayoutConstraint.activate(placed)
            rebuild()
        }
        updateEdges(in: playerView)
    }

    func append(_ new: [LiveChatMessage]) {
        let fresh = Array(new.suffix(Self.maxBurst))
        guard !fresh.isEmpty else {
            return
        }
        messages.append(contentsOf: fresh)
        for message in fresh {
            addRow(for: message)
        }
        let extra = rows.count - Self.maxMessages
        if extra > 0 {
            messages.removeFirst(extra)
            rows.prefix(extra).forEach { $0.removeFromSuperview() }
            rows.removeFirst(extra)
        }
        applyPanel()
        setNeedsLayout()
    }

    func clear() {
        messages = []
        rows.forEach { $0.removeFromSuperview() }
        rows = []
        applyPanel()
    }

    private func addRow(for message: LiveChatMessage) {
        let row = LiveChatRowView(message: message, look: look)
        rows.append(row)
        addSubview(row)
    }

    /// The look changed: the same messages, drawn again.
    private func rebuild() {
        look = LiveChatLook.current
        rows.forEach { $0.removeFromSuperview() }
        rows = []
        for message in messages {
            addRow(for: message)
        }
        applyPanel()
        setNeedsLayout()
    }

    /// The dark panel of the two panel styles; nothing while there is no
    /// message to put on it.
    private func applyPanel() {
        let alpha = look.style.hasPanel && !rows.isEmpty ? LiveChatOptions.opacity * 0.85 : 0
        let color = UIColor(white: 0.06, alpha: CGFloat(alpha))
        if backgroundColor != color {
            backgroundColor = color
        }
    }

    /// Clear of the buttons along the top and of the seek bar, at the size
    /// the controls are drawn; under the title and the clock in fullscreen.
    private func updateEdges(in playerView: VideoPlayerView) {
        let scale = playerView.extras.controlScale
        let top = (playerView.isFullscreen ? 28 + 58 * scale : 28 + 36 * scale).rounded()
        let bottom = -(44 + 36 * scale).rounded()
        if topEdge?.constant != top {
            topEdge?.constant = top
        }
        if bottomEdge?.constant != bottom {
            bottomEdge?.constant = bottom
        }
    }

    private func placement(in playerView: VideoPlayerView) -> [NSLayoutConstraint] {
        let share = CGFloat(LiveChatOptions.width)
        let width = widthAnchor.constraint(equalTo: playerView.widthAnchor, multiplier: share)
        width.priority = .defaultHigh
        let guide = playerView.controlsView.safeAreaLayoutGuide
        let side = LiveChatOptions.isLeft
            ? leadingAnchor.constraint(equalTo: guide.leadingAnchor, constant: 12)
            : trailingAnchor.constraint(equalTo: guide.trailingAnchor, constant: -12)
        let top = topAnchor.constraint(equalTo: guide.topAnchor, constant: 64)
        let bottom = bottomAnchor.constraint(equalTo: guide.bottomAnchor, constant: -80)
        // A very short player has no room between the two rows of
        // controls; the chat then gives way instead of the layout.
        bottom.priority = UILayoutPriority(999)
        topEdge = top
        bottomEdge = bottom
        return [width, widthAnchor.constraint(greaterThanOrEqualToConstant: 200), top, bottom, side]
    }
}
