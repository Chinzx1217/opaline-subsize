import UIKit

/// Which side of the picture the fullscreen panels come in from
/// (Settings → Playback); both rest on the right unless moved.
enum PanelSide {
    static let commentsLeftKey = "player_commentsLeft"
    static let chaptersLeftKey = "player_chaptersLeft"

    static var commentsOnLeft: Bool {
        UserDefaults.standard.bool(forKey: commentsLeftKey)
    }

    static var chaptersOnLeft: Bool {
        UserDefaults.standard.bool(forKey: chaptersLeftKey)
    }
}

/// A panel beside a fullscreen video: the comments, or the video's title
/// and description. It sits in the window above the player, not inside it,
/// so its list scrolls and takes taps without the player's own gestures
/// answering first. The arrow, a tap on the picture or a swipe towards the
/// edge closes it.
final class FullscreenSidePanel: UIView {
    let content: UIView
    /// Covers the whole screen (the comments' full-screen button).
    var isFull = false
    /// Set for the comments: held upright, the picture moves to the top
    /// and the panel takes the space under it instead of covering it.
    weak var playerView: UIView?
    /// Height over width of the picture, for the upright layout.
    var videoAspect: CGFloat = 9 / 16
    private let backdrop = UIButton(type: .custom)
    private let panel = UIView()
    private let closeButton = UIButton(type: .custom)
    private let isLeft: Bool
    private let onClosed: () -> Void

    private var hiddenTransform: CGAffineTransform {
        if isBelowVideo {
            return CGAffineTransform(translationX: 0, y: panel.bounds.height)
        }
        let width = panel.bounds.width
        return CGAffineTransform(translationX: isLeft ? -width : width, y: 0)
    }

    private var isBelowVideo: Bool {
        playerView != nil && !isFull && bounds.height > bounds.width
    }

    private var videoHeight: CGFloat {
        min(bounds.width * videoAspect, bounds.height * 0.5).rounded()
    }

    init(content: UIView, isLeft: Bool, onClosed: @escaping () -> Void) {
        self.content = content
        self.isLeft = isLeft
        self.onClosed = onClosed
        super.init(frame: .zero)
        backdrop.backgroundColor = UIColor(white: 0, alpha: 0.2)
        backdrop.addTarget(self, action: #selector(close), for: .touchUpInside)
        addSubview(backdrop)
        panel.clipsToBounds = true
        addSubview(panel)
        content.translatesAutoresizingMaskIntoConstraints = true
        content.isHidden = false
        panel.addSubview(content)
        closeButton.setImage(Self.arrowIcon(pointsLeft: isLeft), for: .normal)
        closeButton.tintColor = ThemeManager.shared.primaryText
        closeButton.addTarget(self, action: #selector(close), for: .touchUpInside)
        closeButton.addTapFeedback()
        panel.addSubview(closeButton)
        let swipe = UISwipeGestureRecognizer(target: self, action: #selector(close))
        swipe.direction = isLeft ? .left : .right
        panel.addGestureRecognizer(swipe)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    /// A chevron pointing the way the panel leaves.
    private static func arrowIcon(pointsLeft: Bool) -> UIImage {
        let size = CGSize(width: 22, height: 22)
        let near: CGFloat = pointsLeft ? 14 : 8
        let far: CGFloat = pointsLeft ? 7.5 : 14.5
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            UIColor.black.setStroke()
            let path = UIBezierPath()
            path.move(to: CGPoint(x: near, y: 4.5))
            path.addLine(to: CGPoint(x: far, y: 11))
            path.addLine(to: CGPoint(x: near, y: 17.5))
            path.lineWidth = 2
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            path.stroke()
        }
        return image.withRenderingMode(.alwaysTemplate)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Upright under the picture the picture stays live: no dimming, and
        // taps on it reach the player.
        backdrop.frame = isBelowVideo ? .zero : bounds
        guard panel.transform.isIdentity else {
            return
        }
        panel.frame = panelFrame()
        // Clear of a status bar that is showing (the page in landscape).
        let top = isBelowVideo ? 0 : safeAreaInsets.top
        content.frame = panel.bounds.inset(by: UIEdgeInsets(top: top, left: 0, bottom: 0, right: 0))
        closeButton.frame = CGRect(x: panel.bounds.width - 50, y: 8 + top, width: 44, height: 44)
        let down: CGFloat = isLeft ? -.pi / 2 : .pi / 2
        closeButton.transform = isBelowVideo ? CGAffineTransform(rotationAngle: down) : .identity
        placePlayer()
        // A rotation resets the player to the whole window after this pass.
        DispatchQueue.main.async { [weak self] in
            self?.placePlayer()
        }
    }

    /// Animated switch between beside the picture and the whole screen.
    func setFull(_ full: Bool) {
        isFull = full
        setNeedsLayout()
        UIView.animate(withDuration: 0.25) {
            self.layoutIfNeeded()
        }
    }

    private func panelFrame() -> CGRect {
        if isFull {
            return bounds
        }
        if isBelowVideo {
            let top = videoHeight
            return CGRect(x: 0, y: top, width: bounds.width, height: bounds.height - top)
        }
        let width = min(420, max(300, bounds.width * 0.42))
        let left = isLeft ? 0 : bounds.width - width
        return CGRect(x: left, y: 0, width: width, height: bounds.height)
    }

    /// Upright, the picture shrinks to the top strip; otherwise it fills
    /// the screen again. A rotated (iPhone) player is left alone.
    private func placePlayer() {
        guard let playerView,
              playerView.superview === superview,
              playerView.transform.isIdentity
        else {
            return
        }
        let target = isBelowVideo
            ? CGRect(x: 0, y: 0, width: bounds.width, height: videoHeight)
            : bounds
        if playerView.frame != target {
            playerView.frame = target
        }
    }

    /// Only the position moves: one transform on a single layer stays
    /// smooth on old hardware, where animating layout does not.
    func slideIn() {
        layoutIfNeeded()
        panel.transform = hiddenTransform
        backdrop.alpha = 0
        UIView.animate(
            withDuration: 0.34,
            delay: 0,
            usingSpringWithDamping: 0.92,
            initialSpringVelocity: 0.4,
            options: [.allowUserInteraction, .beginFromCurrentState],
            animations: {
                self.panel.transform = .identity
                self.backdrop.alpha = 1
            },
            completion: nil
        )
    }

    /// Without the slide: fullscreen is ending, or another panel takes over.
    func removeNow() {
        guard superview != nil else {
            return
        }
        if let playerView, playerView.superview === superview, playerView.transform.isIdentity {
            playerView.frame = bounds
        }
        removeFromSuperview()
        onClosed()
    }

    @objc
    func close() {
        endEditing(true)
        UIView.animate(
            withDuration: 0.22,
            delay: 0,
            options: [.curveEaseIn, .beginFromCurrentState],
            animations: {
                self.panel.transform = self.hiddenTransform
                self.backdrop.alpha = 0
            },
            completion: { _ in
                self.removeNow()
            }
        )
    }
}

/// The title, the line under it, the channel and the description, as one
/// scrolling text: what tapping the title of a fullscreen video shows.
final class VideoInfoPanelView: UIView {
    private let header = UILabel()
    private let divider = UIView()
    private let textView = UITextView()

    init(title: String, details: [String], description: String) {
        super.init(frame: .zero)
        let theme = ThemeManager.shared
        backgroundColor = theme.surface
        header.text = "player.info.title".localized
        header.textColor = theme.primaryText
        header.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
        divider.backgroundColor = theme.separator
        textView.isEditable = false
        textView.backgroundColor = .clear
        textView.dataDetectorTypes = .link
        textView.tintColor = theme.accent
        textView.textContainerInset = UIEdgeInsets(top: 14, left: 12, bottom: 24, right: 12)
        textView.attributedText = Self.text(title: title, details: details, body: description)
        let parts: [UIView] = [header, divider, textView]
        parts.forEach(addSubview)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    private static func text(
        title: String,
        details: [String],
        body: String
    ) -> NSAttributedString {
        let theme = ThemeManager.shared
        let spaced = NSMutableParagraphStyle()
        spaced.paragraphSpacing = 8
        let text = NSMutableAttributedString(string: title + "\n", attributes: [
            .font: UIFont.systemFont(ofSize: 18, weight: .semibold),
            .foregroundColor: theme.primaryText,
            .paragraphStyle: spaced
        ])
        for line in details where !line.isEmpty {
            text.append(NSAttributedString(string: line + "\n", attributes: [
                .font: UIFont.systemFont(ofSize: 13),
                .foregroundColor: theme.secondaryText,
                .paragraphStyle: spaced
            ]))
        }
        text.append(NSAttributedString(string: "\n" + body, attributes: [
            .font: UIFont.systemFont(ofSize: 14),
            .foregroundColor: theme.primaryText
        ]))
        return text
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let width = bounds.width
        header.frame = CGRect(x: 16, y: 8, width: width - 76, height: 44)
        divider.frame = CGRect(x: 0, y: 58, width: width, height: 0.5)
        textView.frame = CGRect(x: 0, y: 58.5, width: width, height: bounds.height - 58.5)
    }
}
