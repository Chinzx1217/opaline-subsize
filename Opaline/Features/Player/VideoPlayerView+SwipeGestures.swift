import AVFoundation
import MediaPlayer
import UIKit

/// State of the optional extras: chapter marks and the drag gestures.
final class PlayerExtrasState {
    enum Swipe {
        case idle, brightness, volume, seek
    }

    var chapterMarks: [VideoChapter] = []
    var ticksDuration: Double = -1
    weak var ticksItem: AVPlayerItem?
    var swipe = Swipe.idle
    var startLevel: CGFloat = 0
    var startProgress: Double = 0
    var volumeSlider: UISlider?
    /// The video the subtitle lines on screen belong to.
    var subtitleVideoId: String?
    let clockLabel = UILabel()
    let minimizeButton = UIButton(type: .custom)
    let titleLabel = UILabel()
    var onMinimize: (() -> Void)?
    let commentsButton = UIButton(type: .system)
    var onComments: (() -> Void)?
    /// The buttons at the top right, closed up around any that is hidden.
    let topRow = UIStackView()
    let titleButton = UIButton(type: .custom)
    let timeButton = UIButton(type: .custom)
    var onTitle: (() -> Void)?
    /// The time label counts down what is left instead of up.
    var showsRemaining = false
    var qualityHeight: NSLayoutConstraint?
    var clockTimer: Timer?
    var clockKey = ""
    /// The size the controls were last drawn at (see ControlScale).
    var controlScale: CGFloat = 1
    var baseSizes: [NSLayoutConstraint: CGFloat] = [:]
    var qualityMinWidth: NSLayoutConstraint?
    /// Where the last double tap landed: the seek ripple starts there.
    var tapPoint = CGPoint.zero
    /// Live chat on/off, and the overlay it shows on the picture.
    let chatButton = UIButton(type: .system)
    var onChat: (() -> Void)?
    /// A long press on that button: the list, or the messages flying by.
    var onChatHold: (() -> Void)?
    /// What the once-a-second part of the progress tick last ran for.
    var slowTickKey = 0
    var lastSlowTick = Date.distantPast
    /// Progress ticks of a live stream, which has no time to report.
    var onLiveTick: (() -> Void)?
    /// How far behind the newest point a live stream plays on its own:
    /// "LIVE" means no further back than that. Measured per item.
    var liveBaseline: Double?
    weak var liveItem: AVPlayerItem?
    /// The "/" between the time and the total, hidden for a live stream.
    weak var slashLabel: UILabel?
}

/// Optional drags, both off until turned on in Settings → Playback:
/// up/down in fullscreen sets the brightness (left half) or the volume
/// (right half); sideways anywhere scrubs through the video.
extension VideoPlayerView {
    private static let levelPanName = "levelPan"

    func addLevelGesture() {
        let pan = UIPanGestureRecognizer(
            target: self,
            action: #selector(handleLevelPan(_:))
        )
        pan.maximumNumberOfTouches = 1
        pan.name = Self.levelPanName
        pan.delegate = self
        addGestureRecognizer(pan)
    }

    /// The optional gestures decide here whether they may start; a swipe
    /// that would leave fullscreen gives way to the level drag.
    func extrasBlock(_ gesture: UIGestureRecognizer) -> Bool {
        if gesture is UISwipeGestureRecognizer {
            return PlayerOptions.swipeLevels && isFullscreen
        }
        guard let pan = gesture as? UIPanGestureRecognizer,
              pan.name == Self.levelPanName
        else {
            return false
        }
        return !levelPanMayBegin(pan)
    }

    private func levelPanMayBegin(_ pan: UIPanGestureRecognizer) -> Bool {
        let hasOverlay = subviews.contains {
            $0 is ChapterPanelView || $0 is PlayerMenuOverlay
        }
        guard !hasOverlay else {
            return false
        }
        let velocity = pan.velocity(in: self)
        if abs(velocity.x) > abs(velocity.y) {
            return PlayerOptions.dragSeek && duration > 0
        }
        return PlayerOptions.swipeLevels && isFullscreen
    }

    @objc
    private func handleLevelPan(_ pan: UIPanGestureRecognizer) {
        switch pan.state {
        case .began:
            beginLevelPan(pan)
        case .changed:
            updateLevelPan(pan)
        case .ended, .cancelled, .failed:
            endLevelPan()
        default:
            break
        }
    }

    private func beginLevelPan(_ pan: UIPanGestureRecognizer) {
        let velocity = pan.velocity(in: self)
        if abs(velocity.x) > abs(velocity.y) {
            guard duration > 0, let time = player?.currentTime() else {
                return
            }
            extras.swipe = .seek
            extras.startProgress = CMTimeGetSeconds(time) / duration
            if !controlsVisible {
                setControls(visible: true, animated: true)
            }
            seekBar.beginExternalScrub()
        } else if pan.location(in: self).x < bounds.midX {
            extras.swipe = .brightness
            extras.startLevel = UIScreen.main.brightness
        } else {
            extras.swipe = .volume
            extras.startLevel = CGFloat(AVAudioSession.sharedInstance().outputVolume)
        }
    }

    private func updateLevelPan(_ pan: UIPanGestureRecognizer) {
        let move = pan.translation(in: self)
        let level = max(0, min(1, extras.startLevel - move.y / max(bounds.height, 1)))
        let percent = Int((level * 100).rounded())
        switch extras.swipe {
        case .seek:
            seekBar.updateExternalScrub(
                to: extras.startProgress + Double(move.x / max(bounds.width, 1))
            )
        case .brightness:
            UIScreen.main.brightness = level
            showHUD(text: "  ☀ \(percent)%  ")
        case .volume:
            setSystemVolume(Float(level))
            showHUD(text: "  ♪ \(percent)%  ")
        case .idle:
            break
        }
    }

    private func endLevelPan() {
        if extras.swipe == .seek {
            seekBar.endExternalScrub()
        } else if extras.swipe != .idle {
            hideHUD(after: 0.6)
        }
        extras.swipe = .idle
    }

    /// The system volume has no public setter; the slider inside a volume
    /// view is the supported way to move it. Kept off-screen.
    private func setSystemVolume(_ level: Float) {
        if extras.volumeSlider == nil {
            let volumeView = MPVolumeView(
                frame: CGRect(x: -2_000, y: -2_000, width: 10, height: 10)
            )
            volumeView.alpha = 0.01
            addSubview(volumeView)
            extras.volumeSlider = volumeView.subviews
                .compactMap { $0 as? UISlider }
                .first
        }
        extras.volumeSlider?.value = level
    }
}
