import AVFoundation
import UIKit

// MARK: - Fullscreen-only controls, and the two tap areas of the overlay

/// The comments button sits at the inner end of the top row of buttons: one
/// tap away while the controls are up, and clear of the seek bar and the
/// gesture areas, so it is not hit by accident.
extension VideoPlayerView {
    private static let remainingKey = "player_showRemaining"

    /// Built like the loop and audio-only buttons beside it: the same kind
    /// of button, an icon from the same set, white, in the same row.
    func setupCommentsButton() {
        let button = extras.commentsButton
        button.setImage(Self.commentsIcon(), for: .normal)
        button.tintColor = .white
        button.accessibilityLabel = "player.comments.title".localized
        button.addTarget(self, action: #selector(commentsTapped), for: .touchUpInside)
        button.addTapFeedback()
        button.isHidden = true
        addTopRowButton(button)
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
        setTopRowButton(extras.commentsButton, hidden: hidden)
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
