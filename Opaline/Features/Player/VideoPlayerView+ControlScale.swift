import UIKit

/// How large the player's buttons and labels are drawn (Settings →
/// Playback). An iPad is held further away than a phone, so it starts a
/// size up.
enum ControlScale {
    static let choices: [Double] = [1, 1.15, 1.3, 1.5, 1.75]
    private static let key = "player_controlScale"

    static var current: Double {
        get {
            let stored = UserDefaults.standard.double(forKey: key)
            if stored > 0 {
                return stored
            }
            return UIDevice.current.userInterfaceIdiom == .pad ? 1.3 : 1
        }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }

    static func title(_ scale: Double) -> String {
        "\(Int((scale * 100).rounded()))%"
    }
}

extension VideoPlayerView {
    private var scaledButtons: [UIButton] {
        [
            settingsButton, pipButton, ccButton, speedButton, audioOnlyButton, loopButton,
            rewindButton, playPauseButton, forwardButton, fullscreenButton,
            extras.minimizeButton, extras.commentsButton, extras.chatButton
        ]
    }

    /// Cheap to call often: it only works when the setting has changed.
    func applyControlScale() {
        let scale = CGFloat(ControlScale.current)
        guard extras.controlScale != scale else {
            return
        }
        extras.controlScale = scale
        scaledButtons.forEach { resize($0, by: scale) }
        scaleLabels(by: scale)
        styleQualityButton()
        updateSpeedButtonTitle()
        extras.clockKey = ""
        setNeedsLayout()
    }

    /// The button's own width and height grow, and its icon with them; the
    /// row around it follows through its constraints.
    private func resize(_ button: UIButton, by scale: CGFloat) {
        var side: CGFloat = 0
        for constraint in button.constraints where isFixedSize(constraint, of: button) {
            let base = extras.baseSizes[constraint] ?? constraint.constant
            extras.baseSizes[constraint] = base
            constraint.constant = (base * scale).rounded()
            side = base
        }
        guard let image = button.image(for: .normal), side > 0 else {
            return
        }
        let isPlain = scale == 1
        let margin = max(0, (side - image.size.width) / 2 * scale)
        button.imageView?.contentMode = .scaleAspectFit
        button.contentHorizontalAlignment = isPlain ? .center : .fill
        button.contentVerticalAlignment = isPlain ? .center : .fill
        button.imageEdgeInsets = isPlain
            ? .zero
            : UIEdgeInsets(top: margin, left: margin, bottom: margin, right: margin)
    }

    private func isFixedSize(_ constraint: NSLayoutConstraint, of button: UIButton) -> Bool {
        guard type(of: constraint) == NSLayoutConstraint.self,
              constraint.firstItem === button,
              constraint.secondItem == nil,
              // Not the one a stack view adds to squeeze a hidden button.
              constraint.identifier == nil,
              constraint.relation == .equal
        else {
            return false
        }
        return constraint.firstAttribute == .width || constraint.firstAttribute == .height
    }

    private func scaleLabels(by scale: CGFloat) {
        let timeFont = UIFont.monospacedDigitSystemFont(ofSize: 12 * scale, weight: .medium)
        currentTimeLabel.font = timeFont
        durationLabel.font = timeFont
        for case let label as UILabel in controlsView.subviews where label.text == "/" {
            label.font = timeFont
        }
        ccButton.titleLabel?.font = UIFont.systemFont(ofSize: 12 * scale, weight: .bold)
        chapterButton.titleLabel?.font = UIFont.systemFont(ofSize: 12 * scale, weight: .semibold)
        extras.titleLabel.font = UIFont.systemFont(ofSize: 15 * scale, weight: .semibold)
    }
}
