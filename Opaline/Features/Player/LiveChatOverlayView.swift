import UIKit

/// The live-chat settings (Settings → Playback).
enum LiveChatOptions {
    static let onKey = "liveChat_on"
    static let leftKey = "liveChat_left"
    static let opacityKey = "liveChat_opacity"
    /// Background of the overlay: none, two see-through steps, solid.
    static let opacityChoices: [Double] = [0, 0.35, 0.6, 1]

    static var isOn: Bool {
        get { UserDefaults.standard.bool(forKey: onKey) }
        set { UserDefaults.standard.set(newValue, forKey: onKey) }
    }

    static var isLeft: Bool {
        UserDefaults.standard.bool(forKey: leftKey)
    }

    static var opacity: Double {
        get { UserDefaults.standard.object(forKey: opacityKey) as? Double ?? 0.35 }
        set { UserDefaults.standard.set(newValue, forKey: opacityKey) }
    }

    static func opacityTitle(_ value: Double) -> String {
        switch value {
        case 0:
            return "settings.liveChat.transparent".localized
        case 1:
            return "settings.liveChat.opaque".localized
        default:
            return "\(Int((value * 100).rounded()))%"
        }
    }
}

/// The chat of a live stream laid over the side of the picture, newest
/// line at the bottom, as in YouTube's own app. It takes no touches: the
/// player's gestures keep working through it.
final class LiveChatOverlayView: UIView {
    private static let maxLines = 40

    private let label = UILabel()
    private var lines: [NSAttributedString] = []
    private var placed: [NSLayoutConstraint] = []
    private var placedLeft = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        clipsToBounds = true
        layer.cornerRadius = 8
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        label.layer.shadowColor = UIColor.black.cgColor
        label.layer.shadowOffset = CGSize(width: 0, height: 1)
        label.layer.shadowRadius = 1.5
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("Not implemented")
    }

    private static func line(for message: LiveChatMessage) -> NSAttributedString {
        let nameColor = message.amount == nil
            ? UIColor(white: 1, alpha: 0.7)
            : UIColor(red: 1, green: 0.8, blue: 0.3, alpha: 1)
        let name = [message.author, message.amount].compactMap { $0 }.joined(separator: " · ")
        let text = NSMutableAttributedString(string: name + "  ", attributes: [
            .font: UIFont.systemFont(ofSize: 12, weight: .semibold),
            .foregroundColor: nameColor
        ])
        text.append(NSAttributedString(string: message.text, attributes: [
            .font: UIFont.systemFont(ofSize: 13),
            .foregroundColor: UIColor.white
        ]))
        return text
    }

    /// Puts the overlay on the picture, on the side and in the look
    /// chosen in Settings; called again whenever the player is rebuilt.
    func place(in playerView: VideoPlayerView) {
        if superview !== playerView {
            removeFromSuperview()
            translatesAutoresizingMaskIntoConstraints = false
            playerView.insertSubview(self, belowSubview: playerView.controlsView)
            placed = []
        }
        let opacity = LiveChatOptions.opacity
        let background = UIColor(white: 0, alpha: CGFloat(opacity) * 0.85)
        if backgroundColor != background {
            backgroundColor = background
            label.layer.shadowOpacity = opacity < 0.5 ? 0.9 : 0
        }
        let isLeft = LiveChatOptions.isLeft
        guard placed.isEmpty || placedLeft != isLeft else {
            return
        }
        NSLayoutConstraint.deactivate(placed)
        placed = placement(in: playerView, isLeft: isLeft)
        placedLeft = isLeft
        NSLayoutConstraint.activate(placed)
    }

    func append(_ messages: [LiveChatMessage]) {
        lines.append(contentsOf: messages.map(Self.line))
        if lines.count > Self.maxLines {
            lines.removeFirst(lines.count - Self.maxLines)
        }
        let text = NSMutableAttributedString()
        for (index, line) in lines.enumerated() {
            if index > 0 {
                text.append(NSAttributedString(string: "\n"))
            }
            text.append(line)
        }
        label.attributedText = text
    }

    func clear() {
        lines = []
        label.attributedText = nil
    }

    private func placement(in host: UIView, isLeft: Bool) -> [NSLayoutConstraint] {
        let width = widthAnchor.constraint(equalTo: host.widthAnchor, multiplier: 0.32)
        width.priority = .defaultHigh
        let guide = host.safeAreaLayoutGuide
        let side = isLeft
            ? leadingAnchor.constraint(equalTo: guide.leadingAnchor, constant: 8)
            : trailingAnchor.constraint(equalTo: guide.trailingAnchor, constant: -8)
        return [
            width,
            widthAnchor.constraint(greaterThanOrEqualToConstant: 180),
            widthAnchor.constraint(lessThanOrEqualToConstant: 340),
            topAnchor.constraint(equalTo: host.topAnchor, constant: 52),
            bottomAnchor.constraint(equalTo: host.bottomAnchor, constant: -64),
            side
        ]
    }
}
