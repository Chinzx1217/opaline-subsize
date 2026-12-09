import UIKit

// MARK: - Top bar, fullscreen only: the comments button

/// It sits at the inner end of the top row of buttons: one tap away while
/// the controls are up, and clear of the seek bar and the gesture areas, so
/// it is not hit by accident.
extension VideoPlayerView {
    private static func commentsIcon() -> UIImage {
        let size = CGSize(width: 26, height: 26)
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            UIColor.white.setStroke()
            let bubble = UIBezierPath(
                roundedRect: CGRect(x: 3, y: 4.5, width: 20, height: 14),
                cornerRadius: 4
            )
            bubble.lineWidth = 2
            bubble.stroke()
            let tail = UIBezierPath()
            tail.move(to: CGPoint(x: 8.5, y: 18.5))
            tail.addLine(to: CGPoint(x: 8.5, y: 23))
            tail.addLine(to: CGPoint(x: 13.5, y: 18.5))
            tail.lineWidth = 2
            tail.lineCapStyle = .round
            tail.lineJoinStyle = .round
            tail.stroke()
        }
        return image.withRenderingMode(.alwaysOriginal)
    }

    func setupCommentsButton() {
        let button = extras.commentsButton
        button.setImage(Self.commentsIcon(), for: .normal)
        button.addTarget(self, action: #selector(commentsTapped), for: .touchUpInside)
        button.addTapFeedback()
        button.isHidden = true
        button.translatesAutoresizingMaskIntoConstraints = false
        controlsView.addSubview(button)
        NSLayoutConstraint.activate([
            button.centerYAnchor.constraint(equalTo: settingsButton.centerYAnchor),
            button.trailingAnchor.constraint(equalTo: loopButton.leadingAnchor, constant: -4),
            button.widthAnchor.constraint(equalToConstant: 36),
            button.heightAnchor.constraint(equalToConstant: 36)
        ])
    }

    /// The arrow and the comments button belong to fullscreen only.
    func setFullscreenButtons(hidden: Bool) {
        extras.minimizeButton.isHidden = hidden
        extras.commentsButton.isHidden = hidden
    }

    @objc
    private func commentsTapped() {
        extras.onComments?()
        scheduleAutoHide()
    }
}
