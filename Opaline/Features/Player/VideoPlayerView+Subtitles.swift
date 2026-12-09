import MediaAccessibility
import UIKit

// MARK: - Subtitle Size

/// Subtitle text size as a multiple of the base size: the one picked in the
/// subtitle menu, or (0, the default) the size of the system's caption style
/// (Settings → Accessibility → Subtitles & Captioning).
enum SubtitleSize {
    static let key = "subtitleSizeScale"
    static let baseFontSize: CGFloat = 16
    static let choices: [Double] = [0, 1, 1.5, 2, 2.5, 3]

    static var stored: Double {
        get { UserDefaults.standard.double(forKey: key) }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }

    static var scale: CGFloat {
        let own = stored
        if own > 0 {
            return CGFloat(own)
        }
        let system = MACaptionAppearanceGetRelativeCharacterSize(.user, nil)
        return min(max(system, 0.5), 4)
    }

    static func title(_ choice: Double) -> String {
        if choice > 0 {
            return "\(Int(choice * 100))%"
        }
        return "player.subtitles.sizeSystem".localized
    }
}

// MARK: - Subtitle Display

extension VideoPlayerView {
    func setSubtitleCues(_ cues: [SubtitleCue]) {
        subtitleCues = cues
        applySubtitleSize()
    }

    func applySubtitleSize() {
        let size = SubtitleSize.baseFontSize * SubtitleSize.scale
        if subtitleLabel.font.pointSize != size {
            subtitleLabel.font = UIFont.systemFont(
                ofSize: size, weight: .semibold
            )
        }
    }

    func clearSubtitles() {
        subtitleCues = []
        subtitleLabel.isHidden = true
        subtitleLabel.text = nil
        ccButton.isSelected = false
    }

    func updateSubtitle(at time: Double) {
        guard !subtitleCues.isEmpty else {
            if !subtitleLabel.isHidden {
                subtitleLabel.isHidden = true
            }
            return
        }
        let cue = activeCue(at: time)
        if let cue {
            if subtitleLabel.text != cue.text {
                subtitleLabel.text = cue.text
            }
            if subtitleLabel.isHidden {
                subtitleLabel.isHidden = false
            }
        } else {
            if !subtitleLabel.isHidden {
                subtitleLabel.isHidden = true
            }
        }
    }

    /// Cue covering `time`, or nil in a gap between cues.
    ///
    /// Cues are time-ordered, so this binary-searches for the last cue
    /// starting at or before `time`. A linear scan here cost ~1500
    /// comparisons per tick on a long video, ten times a second.
    private func activeCue(at time: Double) -> SubtitleCue? {
        var low = 0
        var high = subtitleCues.count - 1
        var found = -1
        while low <= high {
            let mid = (low + high) / 2
            if subtitleCues[mid].start <= time {
                found = mid
                low = mid + 1
            } else {
                high = mid - 1
            }
        }
        guard found >= 0, time < subtitleCues[found].end else {
            return nil
        }
        return subtitleCues[found]
    }

    func setCaptionTracks(
        _ tracks: [SubtitleTrack],
        activeLanguage: String?
    ) {
        setControlAvailability(ccButton, available: !tracks.isEmpty)
        ccButton.isSelected = activeLanguage != nil
    }

    @objc
    func ccTapped() {
        onCCTapped?()
    }
}
