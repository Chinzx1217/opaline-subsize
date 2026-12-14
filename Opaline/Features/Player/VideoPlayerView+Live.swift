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

    /// One more button of the top row, built like its neighbours; like the
    /// loop and audio-only buttons it is tinted while it is on.
    func setupChatButton() {
        let button = extras.chatButton
        button.setImage(Self.chatIcon(), for: .normal)
        button.tintColor = .white
        button.accessibilityLabel = "settings.section.liveChat".localized
        button.addTarget(self, action: #selector(chatTapped), for: .touchUpInside)
        // Held: the button's tap does not fire, and the player's own long
        // press never starts on a button.
        let hold = UILongPressGestureRecognizer(target: self, action: #selector(chatHeld(_:)))
        button.addGestureRecognizer(hold)
        button.addTapFeedback()
        button.isHidden = true
        addTopRowButton(button)
    }

    /// Shown only for a video with a chat: a live stream, or the replay
    /// of one. Cheap to call on every tick.
    func setChatButton(visible: Bool, isOn: Bool) {
        let button = extras.chatButton
        setTopRowButton(button, hidden: !visible)
        let tint = isOn ? ThemeManager.shared.accent : UIColor.white
        if button.tintColor != tint {
            button.tintColor = tint
        }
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

    @objc
    private func chatHeld(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began else {
            return
        }
        extras.onChatHold?()
        scheduleAutoHide()
    }
}
