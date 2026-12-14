import UIKit

// MARK: - The row of buttons at the top right of the controls
//
// One stack view holds them all, so a button that is not shown (audio-only
// on a stream without it, comments outside fullscreen, the chat of a video
// that has none, loop while a queue plays) leaves no hole: the others close
// up towards the gear.

extension VideoPlayerView {
    /// The side of every button in the row before the control size setting
    /// scales it.
    private static let topRowSide: CGFloat = 36

    /// The comment bubble of the app's own icon set, drawn like the loop
    /// and audio-only icons beside it.
    static func commentsIcon() -> UIImage {
        PlayerIcons.playerIcon("icon_comment", size: 26).withRenderingMode(.alwaysTemplate)
    }

    /// The same bubble with two lines of text in it: the live chat.
    static func chatIcon() -> UIImage {
        let size = CGSize(width: 26, height: 26)
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            UIColor.white.setFill()
            UIColor.white.setStroke()
            UIImage(named: "icon_comment")?.draw(in: CGRect(origin: .zero, size: size))
            let lines = UIBezierPath()
            lines.move(to: CGPoint(x: 7.5, y: 9.6))
            lines.addLine(to: CGPoint(x: 18.5, y: 9.6))
            lines.move(to: CGPoint(x: 7.5, y: 13.4))
            lines.addLine(to: CGPoint(x: 14.5, y: 13.4))
            lines.lineWidth = 1.7
            lines.lineCapStyle = .round
            lines.stroke()
        }
        return image.withRenderingMode(.alwaysTemplate)
    }

    /// Adds a button at the inner end of the row: the first one added (the
    /// gear) stays at the edge of the screen.
    func addTopRowButton(_ button: UIButton) {
        let row = extras.topRow
        if row.superview == nil {
            installTopRow(row)
        }
        button.translatesAutoresizingMaskIntoConstraints = false
        let width = button.widthAnchor.constraint(equalToConstant: Self.topRowSide)
        let height = button.heightAnchor.constraint(equalToConstant: Self.topRowSide)
        // Just under required: the row squeezes a hidden button to nothing,
        // and its own size must give way to that without a conflict.
        width.priority = UILayoutPriority(999)
        height.priority = UILayoutPriority(999)
        NSLayoutConstraint.activate([width, height])
        row.insertArrangedSubview(button, at: 0)
    }

    /// Only written when it changes: the row is laid out again each time.
    func setTopRowButton(_ button: UIButton, hidden: Bool) {
        if button.isHidden != hidden {
            button.isHidden = hidden
        }
    }

    private func installTopRow(_ row: UIStackView) {
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 4
        row.translatesAutoresizingMaskIntoConstraints = false
        controlsView.addSubview(row)
        let safeArea = controlsView.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: safeArea.topAnchor, constant: 20),
            row.trailingAnchor.constraint(equalTo: safeArea.trailingAnchor, constant: -28)
        ])
    }
}
