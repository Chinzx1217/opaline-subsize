import UIKit

// MARK: - Clock and battery, top-left of the fullscreen controls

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

    func setupClockBadge() {
        let label = extras.clockLabel
        label.translatesAutoresizingMaskIntoConstraints = false
        label.isHidden = true
        controlsView.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerYAnchor.constraint(equalTo: settingsButton.centerYAnchor),
            label.leadingAnchor.constraint(
                equalTo: controlsView.safeAreaLayoutGuide.leadingAnchor, constant: 28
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
            .font: UIFont.monospacedDigitSystemFont(ofSize: 13, weight: .semibold),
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
}
