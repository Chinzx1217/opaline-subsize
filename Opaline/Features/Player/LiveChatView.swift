import UIKit

/// The messages of a chat — of a live stream, or the replay of a finished
/// one — oldest at the top, newest at the bottom, scrolled by hand. There
/// are two of these per video: one laid over the picture in fullscreen, and
/// one in the panel beside or under the video the rest of the time. Only the
/// one in use draws its rows; the other just remembers the messages.
///
/// It follows the newest message until the reader scrolls up. From then on
/// nothing moves under the finger: a button offers the way back down, and
/// reaching the bottom again resumes following.
final class LiveChatView: UIView {
    static let maxMessages = 120
    /// A burst longer than this only keeps its newest messages: the rest
    /// would be gone before they could be read.
    private static let maxBurst = 30

    let isDocked: Bool
    let scroll = UIScrollView()
    let latestButton = UIButton(type: .system)
    var signature = ""
    var placed: [NSLayoutConstraint] = []
    var topEdge: NSLayoutConstraint?
    var bottomEdge: NSLayoutConstraint?
    /// Drawing its rows: the one of the two that is on screen.
    var isActive = false {
        didSet {
            guard isActive != oldValue else {
                return
            }
            isHidden = !isActive
            rebuild()
        }
    }

    /// Docked only: a message was pressed and held.
    var onHold: ((LiveChatMessage) -> Void)?
    var messages: [LiveChatMessage] = []
    var rows: [LiveChatRowView] = []
    private(set) var look = LiveChatLook.overlay
    var isFollowing = true
    var unread = 0
    private var contentHeight: CGFloat = 0
    private var laidSize = CGSize.zero

    private var margin: CGFloat {
        isDocked || look.style.hasPanel ? 12 : 2
    }

    /// The offset that shows the newest message; above the top while the
    /// messages do not fill the view, which keeps them at its bottom.
    var bottomOffset: CGFloat {
        contentHeight - bounds.height
    }

    init(isDocked: Bool) {
        self.isDocked = isDocked
        super.init(frame: .zero)
        isHidden = true
        clipsToBounds = true
        layer.cornerRadius = isDocked ? 0 : 12
        setupScroll()
        setupLatestButton()
        setupHold()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("Not implemented")
    }

    /// True for a touch that began on a chat: the player's own gestures
    /// leave those alone.
    static func owns(_ touch: UITouch) -> Bool {
        var current = touch.view
        while let candidate = current {
            if candidate is LiveChatView {
                return true
            }
            current = candidate.superview
        }
        return false
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if !isDocked {
            // A very small picture (Slide Over, a narrow split) has no room
            // for a chat on top of what is being watched.
            let host = superview?.bounds.size ?? .zero
            let hasRoom = host.width >= 360 && host.height >= 170
            if (alpha > 0) != hasRoom {
                alpha = hasRoom ? 1 : 0
            }
        }
        guard laidSize != bounds.size else {
            return
        }
        laidSize = bounds.size
        scroll.frame = bounds
        layoutRows()
        placeLatestButton()
    }

    /// Over the picture the chat only takes the touches that land on its
    /// messages; above the first one the player's gestures work as ever.
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        guard !isDocked, hit != nil, !(hit is UIControl) else {
            return hit
        }
        return point.y >= bounds.height - contentHeight ? hit : nil
    }

    func append(_ new: [LiveChatMessage]) {
        let fresh = Array(new.suffix(Self.maxBurst))
        guard !fresh.isEmpty else {
            return
        }
        messages.append(contentsOf: fresh)
        let extra = messages.count - Self.maxMessages
        if extra > 0 {
            messages.removeFirst(extra)
        }
        guard isActive else {
            return
        }
        for message in fresh {
            addRow(for: message)
        }
        let shift = dropOldestRows(extra)
        if !isFollowing {
            unread += fresh.count
        }
        applyPanel()
        layoutRows()
        if !isFollowing, shift > 0 {
            // What was being read stays where it is while the oldest
            // messages leave above it.
            let top = -scroll.contentInset.top
            scroll.contentOffset.y = max(top, scroll.contentOffset.y - shift)
        }
        updateLatestButton()
    }

    /// Returns the height that left with them.
    private func dropOldestRows(_ count: Int) -> CGFloat {
        guard count > 0, rows.count > count else {
            return 0
        }
        let height = max(0, rows[count].frame.minY - rows[0].frame.minY)
        rows.prefix(count).forEach { $0.removeFromSuperview() }
        rows.removeFirst(count)
        return height
    }

    func clear() {
        messages = []
        rebuild()
    }

    /// The look, the place or the messages changed: drawn again from the
    /// start, at the newest message.
    func rebuild() {
        look = isDocked ? .docked(ThemeManager.shared) : .overlay
        rows.forEach { $0.removeFromSuperview() }
        rows = []
        isFollowing = true
        unread = 0
        if isActive {
            for message in messages {
                addRow(for: message)
            }
        }
        applyPanel()
        layoutRows()
        updateLatestButton()
    }

    private func addRow(for message: LiveChatMessage) {
        let row = LiveChatRowView(message: message, look: look)
        rows.append(row)
        scroll.addSubview(row)
    }

    /// Top to bottom, by frames: a busy chat adds several rows a second.
    func layoutRows() {
        let width = bounds.width - margin * 2
        guard width > 0, bounds.height > 0 else {
            return
        }
        let spacing = (look.style.rowSpacing * look.fontSize / 15).rounded()
        let pad: CGFloat = isDocked ? 10 : margin
        var top = pad
        for row in rows {
            let height = row.height(for: width)
            row.frame = CGRect(x: margin, y: top, width: width, height: height)
            top += height + spacing
        }
        contentHeight = rows.isEmpty ? 0 : top - spacing + pad
        scroll.contentSize = CGSize(width: bounds.width, height: contentHeight)
        // Fewer messages than fit: they sit at the bottom, as in a chat.
        let inset = max(0, bounds.height - contentHeight)
        if scroll.contentInset.top != inset {
            scroll.contentInset.top = inset
        }
        if inset > 0 {
            isFollowing = true
        }
        if isFollowing {
            scroll.contentOffset.y = bottomOffset
        }
    }

    /// The dark panel of the two panel styles, over the picture only;
    /// nothing while there is no message to put on it.
    func applyPanel() {
        let hasPanel = !isDocked && look.style.hasPanel && !rows.isEmpty
        let alpha = hasPanel ? LiveChatOptions.opacity * 0.85 : 0
        let color = UIColor(white: 0.06, alpha: CGFloat(alpha))
        if backgroundColor != color {
            backgroundColor = color
        }
    }

    private func setupScroll() {
        scroll.delegate = self
        scroll.alwaysBounceVertical = true
        scroll.scrollsToTop = false
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.indicatorStyle = isDocked ? .default : .white
        scroll.keyboardDismissMode = isDocked ? .onDrag : .none
        addSubview(scroll)
    }
}
