import UIKit

/// What a double tap on a side of the picture shows: that side lights up
/// behind a wide arc, a ripple spreads from the finger, three arrows run in
/// the direction of the seek and the seconds add up underneath. One view
/// stays for a whole burst of taps, so nothing blinks between them.
final class SeekRippleView: UIView {
    private static let arrowSize = CGSize(width: 13, height: 16)
    private static let arrowGap: CGFloat = 3
    private static let pulseKey = "pulse"

    private let isForward: Bool
    private let arc = CAShapeLayer()
    private let label = UILabel()
    private var arrows: [CAShapeLayer] = []
    private var hideWork: DispatchWorkItem?

    init(isForward: Bool) {
        self.isForward = isForward
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        alpha = 0
        backgroundColor = UIColor.white.withAlphaComponent(0.14)
        layer.mask = arc
        label.textColor = .white
        label.font = UIFont.systemFont(ofSize: 14, weight: .semibold)
        label.textAlignment = .center
        addSubview(label)
        for _ in 0..<3 {
            let arrow = CAShapeLayer()
            arrow.fillColor = UIColor.white.cgColor
            arrow.opacity = 0.3
            layer.addSublayer(arrow)
            arrows.append(arrow)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let size = bounds.size
        // An oval twice as wide as the view: only its inner arc is seen.
        let oval = CGRect(
            x: isForward ? 0 : -size.width,
            y: -size.height * 0.3,
            width: size.width * 2,
            height: size.height * 1.6
        )
        arc.frame = bounds
        arc.path = UIBezierPath(ovalIn: oval).cgPath
        layoutContent()
        CATransaction.commit()
    }

    /// Called for every tap of a burst.
    func show(text: String, from point: CGPoint) {
        label.text = text
        addRipple(at: point)
        startArrows()
        UIView.animate(
            withDuration: 0.15,
            delay: 0,
            options: [.beginFromCurrentState, .curveEaseOut],
            animations: { self.alpha = 1 },
            completion: nil
        )
        hideWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.fadeOut()
        }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.75, execute: work)
    }

    /// Gone at once: the other side was tapped.
    func dismiss() {
        hideWork?.cancel()
        layer.removeAllAnimations()
        alpha = 0
        stopArrows()
    }

    /// Arrows and seconds sit a little towards the outer edge, where the
    /// arc leaves the most room.
    private func layoutContent() {
        let arrow = Self.arrowSize
        let centerX = bounds.width * (isForward ? 0.58 : 0.42)
        let rowWidth = arrow.width * 3 + Self.arrowGap * 2
        let top = bounds.midY - arrow.height - 2
        for (index, layer) in arrows.enumerated() {
            let offset = CGFloat(index) * (arrow.width + Self.arrowGap)
            layer.frame = CGRect(
                x: centerX - rowWidth / 2 + offset,
                y: top,
                width: arrow.width,
                height: arrow.height
            )
            layer.path = arrowPath().cgPath
        }
        label.frame = CGRect(x: centerX - 70, y: bounds.midY + 4, width: 140, height: 20)
    }

    private func arrowPath() -> UIBezierPath {
        let size = Self.arrowSize
        let tip = isForward ? size.width : 0
        let base = isForward ? 0 : size.width
        let path = UIBezierPath()
        path.move(to: CGPoint(x: base, y: 0))
        path.addLine(to: CGPoint(x: tip, y: size.height / 2))
        path.addLine(to: CGPoint(x: base, y: size.height))
        path.close()
        return path
    }

    private func addRipple(at point: CGPoint) {
        let radius = max(bounds.width, bounds.height)
        let circle = CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2)
        let ripple = CAShapeLayer()
        ripple.path = UIBezierPath(ovalIn: circle).cgPath
        ripple.position = point
        ripple.fillColor = UIColor.white.withAlphaComponent(0.2).cgColor
        ripple.opacity = 0
        layer.insertSublayer(ripple, at: 0)
        let grow = CABasicAnimation(keyPath: "transform.scale")
        grow.fromValue = 0.08
        grow.toValue = 1
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 1
        fade.toValue = 0
        let group = CAAnimationGroup()
        group.animations = [grow, fade]
        group.duration = 0.6
        group.timingFunction = CAMediaTimingFunction(name: .easeOut)
        CATransaction.begin()
        CATransaction.setCompletionBlock {
            ripple.removeFromSuperlayer()
        }
        ripple.add(group, forKey: nil)
        CATransaction.commit()
    }

    /// Each arrow lights up a beat after the one before it, away from the
    /// middle of the picture.
    private func startArrows() {
        guard arrows.first?.animation(forKey: Self.pulseKey) == nil else {
            return
        }
        for (index, layer) in arrows.enumerated() {
            let order = isForward ? index : arrows.count - 1 - index
            let pulse = CAKeyframeAnimation(keyPath: "opacity")
            pulse.values = [0.3, 1, 0.3, 0.3]
            pulse.keyTimes = [0, 0.25, 0.55, 1]
            pulse.duration = 0.8
            // The same pulse, started later in its cycle for each arrow.
            pulse.timeOffset = 0.8 - Double(order) * 0.17
            pulse.repeatCount = .infinity
            layer.add(pulse, forKey: Self.pulseKey)
        }
    }

    private func stopArrows() {
        arrows.forEach { $0.removeAnimation(forKey: Self.pulseKey) }
    }

    private func fadeOut() {
        UIView.animate(
            withDuration: 0.25,
            delay: 0,
            options: [.beginFromCurrentState, .curveEaseIn],
            animations: { self.alpha = 0 },
            completion: { [weak self] finished in
                if finished {
                    self?.stopArrows()
                }
            }
        )
    }
}
