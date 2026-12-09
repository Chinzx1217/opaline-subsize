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

/// The comments beside a fullscreen video. It sits in the window above the
/// player, not inside it, so the list scrolls and its rows take taps without
/// the player's own gestures answering first. The arrow, a tap on the
/// picture or a swipe towards the edge closes it.
final class FullscreenCommentsView: UIView {
    private let backdrop = UIButton(type: .custom)
    private let panel = UIView()
    private let closeButton = UIButton(type: .custom)
    private let content: UIView
    private let isLeft: Bool
    private let onClosed: () -> Void

    private var hiddenTransform: CGAffineTransform {
        let width = panel.bounds.width
        return CGAffineTransform(translationX: isLeft ? -width : width, y: 0)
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
        backdrop.frame = bounds
        guard panel.transform.isIdentity else {
            return
        }
        let width = min(420, max(300, bounds.width * 0.42))
        panel.frame = CGRect(
            x: isLeft ? 0 : bounds.width - width,
            y: 0,
            width: width,
            height: bounds.height
        )
        content.frame = panel.bounds
        closeButton.frame = CGRect(x: width - 50, y: 8, width: 44, height: 44)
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

    /// Without the slide: fullscreen itself is ending.
    func removeNow() {
        guard superview != nil else {
            return
        }
        removeFromSuperview()
        onClosed()
    }

    @objc
    func close() {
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
