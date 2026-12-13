import AVFoundation
import UIKit

// MARK: - Live streams: the time label, the seek bar and the chat button
//
// A live item has no duration, so the normal progress path stays off. The
// label then reads "LIVE" at the newest point and "-m:ss" when the user has
// gone back, as in YouTube; the bar spans the stream's seekable window.

extension VideoPlayerView {
    /// Closer than this to where the stream plays on its own still counts
    /// as live.
    private static let liveSlack: Double = 3

    /// The seekable window of a live stream; nil for anything else.
    var liveWindow: CMTimeRange? {
        guard duration <= 0,
              let item = player?.currentItem,
              item.status == .readyToPlay,
              item.duration.isIndefinite,
              let range = item.seekableTimeRanges.last?.timeRangeValue,
              range.duration.seconds > 1
        else {
            return nil
        }
        return range
    }

    var isLiveStream: Bool {
        liveWindow != nil
    }

    private static func chatIcon(isOn: Bool) -> UIImage {
        let size = CGSize(width: 26, height: 26)
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            UIColor.white.setStroke()
            UIColor.white.setFill()
            let bubble = UIBezierPath(
                roundedRect: CGRect(x: 3, y: 4, width: 20, height: 15),
                cornerRadius: 3
            )
            bubble.lineWidth = 2
            if isOn {
                bubble.fill()
            }
            bubble.stroke()
            let lines = UIBezierPath()
            for row in [9.0, 13.5] {
                lines.move(to: CGPoint(x: 7, y: row))
                lines.addLine(to: CGPoint(x: row < 10 ? 19 : 15, y: row))
            }
            lines.lineWidth = 1.8
            lines.lineCapStyle = .round
            if isOn {
                UIColor.black.setStroke()
            }
            lines.stroke()
        }
        return image.withRenderingMode(.alwaysOriginal)
    }

    func setupChatButton() {
        let button = extras.chatButton
        button.setImage(Self.chatIcon(isOn: false), for: .normal)
        button.addTarget(self, action: #selector(chatTapped), for: .touchUpInside)
        button.addTapFeedback()
        button.isHidden = true
        button.translatesAutoresizingMaskIntoConstraints = false
        controlsView.addSubview(button)
        let comments = extras.commentsButton
        NSLayoutConstraint.activate([
            button.centerYAnchor.constraint(equalTo: settingsButton.centerYAnchor),
            button.trailingAnchor.constraint(equalTo: comments.leadingAnchor, constant: -4),
            button.widthAnchor.constraint(equalToConstant: 36),
            button.heightAnchor.constraint(equalToConstant: 36)
        ])
    }

    /// Shown only while a live stream with a chat is playing.
    func setChatButton(visible: Bool, isOn: Bool) {
        extras.chatButton.isHidden = !visible
        extras.chatButton.setImage(Self.chatIcon(isOn: isOn), for: .normal)
    }

    /// Runs on the progress ticks of an item without a duration.
    func updateLiveProgress(time: CMTime) {
        guard let window = liveWindow else {
            return
        }
        let behind = window.end.seconds - time.seconds
        let baseline = liveBaseline(behind: behind)
        extras.onLiveTick?()
        guard controlsVisible, !seekBar.isScrubbing else {
            return
        }
        let stamp = liveStamp(behind: behind - baseline)
        if currentTimeLabel.text != stamp {
            currentTimeLabel.text = stamp
        }
        if durationLabel.text?.isEmpty == false {
            durationLabel.text = ""
        }
        extras.slashLabel?.isHidden = true
        let span = window.duration.seconds - baseline
        let played = time.seconds - window.start.seconds
        seekBar.setProgress(span > 0 ? min(1, max(0, played / span)) : 1)
    }

    /// Back to the newest point when behind it; false when already there
    /// or not live, so the tap keeps its usual meaning.
    func jumpToLiveEdge() -> Bool {
        guard let window = liveWindow, let player else {
            return false
        }
        let baseline = extras.liveBaseline ?? 0
        let behind = window.end.seconds - player.currentTime().seconds - baseline
        guard behind >= Self.liveSlack else {
            return false
        }
        let target = CMTime(seconds: window.end.seconds - baseline, preferredTimescale: 600)
        player.seek(to: target)
        currentTimeLabel.text = "player.live.now".localized
        return true
    }

    /// Scrub position (0…1) as a time; within the live window for a stream.
    func scrubTime(_ progress: Double) -> Double {
        guard let window = liveWindow else {
            return progress * duration
        }
        let span = window.duration.seconds - (extras.liveBaseline ?? 0)
        return window.start.seconds + progress * max(0, span)
    }

    /// The label while the thumb is dragged.
    func scrubStamp(_ progress: Double) -> String {
        guard let window = liveWindow else {
            return timeStamp(progress * duration)
        }
        let behind = window.end.seconds - scrubTime(progress)
        return liveStamp(behind: behind - (extras.liveBaseline ?? 0))
    }

    private func liveStamp(behind: Double) -> String {
        behind < Self.liveSlack ? "player.live.now".localized : "-" + formatTime(behind)
    }

    /// The first distance measured for an item is where it plays on its
    /// own; it only ever shrinks (a stream that caught up).
    private func liveBaseline(behind: Double) -> Double {
        let item = player?.currentItem
        if extras.liveItem !== item {
            extras.liveItem = item
            extras.liveBaseline = nil
        }
        let baseline = min(extras.liveBaseline ?? behind, max(0, behind), 30)
        extras.liveBaseline = baseline
        return baseline
    }

    @objc
    private func chatTapped() {
        extras.onChat?()
        scheduleAutoHide()
    }
}
