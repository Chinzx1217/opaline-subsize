import AVFoundation
import UIKit

// MARK: - Fullscreen-only controls, and the two tap areas of the overlay

/// The comments button sits at the inner end of the top row of buttons: one
/// tap away while the controls are up, and clear of the seek bar and the
/// gesture areas, so it is not hit by accident.
extension VideoPlayerView {
    private static let remainingKey = "player_showRemaining"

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

    /// Clear buttons over the title (opens the video's details) and over
    /// the time (switches between time played and time left).
    func setupTapAreas() {
        let title = extras.titleButton
        let time = extras.timeButton
        title.addTarget(self, action: #selector(titleTapped), for: .touchUpInside)
        time.addTarget(self, action: #selector(timeTapped), for: .touchUpInside)
        for button in [title, time] {
            button.translatesAutoresizingMaskIntoConstraints = false
            controlsView.addSubview(button)
        }
        title.isHidden = true
        extras.showsRemaining = UserDefaults.standard.bool(forKey: Self.remainingKey)
        let label = extras.titleLabel
        NSLayoutConstraint.activate([
            title.leadingAnchor.constraint(equalTo: label.leadingAnchor),
            title.trailingAnchor.constraint(equalTo: label.trailingAnchor),
            title.topAnchor.constraint(equalTo: label.topAnchor, constant: -10),
            title.bottomAnchor.constraint(equalTo: label.bottomAnchor, constant: 10),
            time.leadingAnchor.constraint(equalTo: currentTimeLabel.leadingAnchor, constant: -8),
            time.trailingAnchor.constraint(equalTo: durationLabel.trailingAnchor),
            time.topAnchor.constraint(equalTo: currentTimeLabel.topAnchor, constant: -10),
            time.bottomAnchor.constraint(equalTo: currentTimeLabel.bottomAnchor, constant: 10)
        ])
    }

    /// Arrow, title, clock and comments button belong to fullscreen only.
    func setFullscreenButtons(hidden: Bool) {
        extras.minimizeButton.isHidden = hidden
        extras.commentsButton.isHidden = hidden
        extras.titleLabel.isHidden = hidden
        extras.titleButton.isHidden = hidden
        extras.clockLabel.isHidden = hidden
    }

    /// The time played, or — after a tap on it — the time left.
    func timeStamp(_ seconds: Double) -> String {
        extras.showsRemaining
            ? "-" + formatTime(max(0, duration - seconds))
            : formatTime(seconds)
    }

    @objc
    private func commentsTapped() {
        extras.onComments?()
        scheduleAutoHide()
    }

    @objc
    private func titleTapped() {
        extras.onTitle?()
        scheduleAutoHide()
    }

    @objc
    private func timeTapped() {
        // Live and behind: back to the newest point instead.
        guard !jumpToLiveEdge() else {
            scheduleAutoHide()
            return
        }
        extras.showsRemaining.toggle()
        UserDefaults.standard.set(extras.showsRemaining, forKey: Self.remainingKey)
        if let time = player?.currentTime(), time.isNumeric, !isLiveStream {
            currentTimeLabel.text = timeStamp(CMTimeGetSeconds(time))
        }
        scheduleAutoHide()
    }
}
