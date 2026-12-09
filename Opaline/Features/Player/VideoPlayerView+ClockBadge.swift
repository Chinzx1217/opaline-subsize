import UIKit

// MARK: - Top-left of the controls: minimise arrow, title, clock and battery

/// Fullscreen hides the status bar, so the controls carry the two things
/// it is missed for: the time of day and the battery.
extension VideoPlayerView {
    private static let clockFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter
    }()

    private static func batteryIcon(level: CGFloat, isCharging: Bool) -> UIImage {
        let size = CGSize(width: 26, height: 12)
        return UIGraphicsImageRenderer(size: size).image { _ in
            let body = CGRect(x: 0.5, y: 0.5, width: 22, height: 11)
            UIColor.white.withAlphaComponent(0.7).setStroke()
            let outline = UIBezierPath(roundedRect: body, cornerRadius: 3)
            outline.lineWidth = 1
            outline.stroke()
            UIColor.white.withAlphaComponent(0.7).setFill()
            let nub = CGRect(x: 23.5, y: 4, width: 2, height: 4)
            UIBezierPath(roundedRect: nub, cornerRadius: 1).fill()
            var fill = UIColor.white
            if isCharging {
                fill = UIColor(red: 0.2, green: 0.84, blue: 0.3, alpha: 1)
            } else if level <= 0.2 {
                fill = UIColor(red: 1, green: 0.27, blue: 0.23, alpha: 1)
            }
            fill.setFill()
            let width = max(2, 19 * min(max(level, 0), 1))
            let charge = CGRect(x: 2, y: 2, width: width, height: 8)
            UIBezierPath(roundedRect: charge, cornerRadius: 1.5).fill()
        }
    }

    private static func minimizeIcon() -> UIImage {
        let size = CGSize(width: 24, height: 24)
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            UIColor.white.setStroke()
            let path = UIBezierPath()
            path.move(to: CGPoint(x: 5, y: 9))
            path.addLine(to: CGPoint(x: 12, y: 16))
            path.addLine(to: CGPoint(x: 19, y: 9))
            path.lineWidth = 2.2
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            path.stroke()
        }
        return image.withRenderingMode(.alwaysOriginal)
    }

    /// Fullscreen only, where the page's own title is out of sight: the
    /// arrow leaves fullscreen, the title sits beside it.
    func setupTitleRow() {
        let button = extras.minimizeButton
        button.setImage(Self.minimizeIcon(), for: .normal)
        button.addTarget(self, action: #selector(minimizeTapped), for: .touchUpInside)
        button.addTapFeedback()
        button.isHidden = true
        let title = extras.titleLabel
        title.textColor = .white
        title.font = UIFont.systemFont(ofSize: 15, weight: .semibold)
        title.isHidden = true
        title.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        for view in [button, title] as [UIView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            controlsView.addSubview(view)
        }
        let safeArea = controlsView.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            button.centerYAnchor.constraint(equalTo: settingsButton.centerYAnchor),
            button.leadingAnchor.constraint(equalTo: safeArea.leadingAnchor, constant: 20),
            button.widthAnchor.constraint(equalToConstant: 36),
            button.heightAnchor.constraint(equalToConstant: 36),
            title.centerYAnchor.constraint(equalTo: button.centerYAnchor),
            title.leadingAnchor.constraint(equalTo: button.trailingAnchor, constant: 4),
            title.trailingAnchor.constraint(
                lessThanOrEqualTo: extras.commentsButton.leadingAnchor, constant: -12
            )
        ])
    }

    func setOverlayTitle(_ text: String) {
        let title = extras.titleLabel
        title.isHidden = !isFullscreen
        setFullscreenButtons(hidden: !isFullscreen)
        if title.text != text {
            title.text = text
        }
    }

    @objc
    private func minimizeTapped() {
        if isFullscreen {
            delegate?.videoPlayerViewDidTapFullscreen(self)
        } else {
            extras.onMinimize?()
        }
    }

    /// Sits under the arrow and the title.
    func setupClockBadge() {
        let label = extras.clockLabel
        label.translatesAutoresizingMaskIntoConstraints = false
        label.isHidden = true
        controlsView.addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: extras.minimizeButton.bottomAnchor),
            label.leadingAnchor.constraint(
                equalTo: extras.minimizeButton.leadingAnchor, constant: 8
            )
        ])
        UIDevice.current.isBatteryMonitoringEnabled = true
        extras.clockTimer = Timer.scheduledTimer(
            withTimeInterval: 1, repeats: true
        ) { [weak self] timer in
            guard let self else {
                timer.invalidate()
                return
            }
            self.refreshClockBadge()
        }
    }

    /// Only redrawn while it can be seen: fullscreen, controls up.
    private func refreshClockBadge() {
        let label = extras.clockLabel
        label.isHidden = !isFullscreen
        setFullscreenButtons(hidden: label.isHidden)
        guard isFullscreen, controlsVisible else {
            return
        }
        let device = UIDevice.current
        let level = CGFloat(device.batteryLevel)
        let isCharging = device.batteryState == .charging || device.batteryState == .full
        let clock = Self.clockFormatter.string(from: Date())
        let key = "\(clock) \(Int(level * 100)) \(isCharging)"
        guard extras.clockKey != key else {
            return
        }
        extras.clockKey = key
        let attributes: [NSAttributedString.Key: Any] = [
            .font: clockFont(),
            .foregroundColor: UIColor.white
        ]
        let text = NSMutableAttributedString(string: clock, attributes: attributes)
        if level >= 0 {
            let icon = NSTextAttachment()
            icon.image = Self.batteryIcon(level: level, isCharging: isCharging)
            icon.bounds = CGRect(x: 0, y: -1.5, width: 26, height: 12)
            text.append(NSAttributedString(string: "   ", attributes: attributes))
            text.append(NSAttributedString(attachment: icon))
            let percent = " \(Int((level * 100).rounded()))%"
            text.append(NSAttributedString(string: percent, attributes: attributes))
        }
        label.attributedText = text
    }

    private func clockFont() -> UIFont {
        UIFont.monospacedDigitSystemFont(ofSize: 13 * extras.controlScale, weight: .semibold)
    }
}
