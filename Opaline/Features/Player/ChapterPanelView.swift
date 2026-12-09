import UIKit

/// One chapter: its picture, its title and where it starts.
final class ChapterCell: UITableViewCell {
    private let picture = ThumbnailImageView(frame: .zero)
    private let titleLabel = UILabel()
    private let timeLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        picture.contentMode = .scaleAspectFill
        picture.clipsToBounds = true
        picture.layer.cornerRadius = 6
        picture.backgroundColor = UIColor(white: 1, alpha: 0.08)
        titleLabel.textColor = .white
        titleLabel.numberOfLines = 2
        timeLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
        timeLabel.textAlignment = .center
        timeLabel.layer.cornerRadius = 4
        timeLabel.layer.masksToBounds = true
        let parts: [UIView] = [picture, titleLabel, timeLabel]
        parts.forEach(contentView.addSubview)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let width = contentView.bounds.width
        picture.frame = CGRect(x: 14, y: 8, width: 96, height: 54)
        let textX: CGFloat = picture.isHidden ? 16 : 122
        titleLabel.frame = CGRect(x: textX, y: 7, width: width - textX - 12, height: 36)
        let timeWidth = timeLabel.intrinsicContentSize.width + 10
        timeLabel.frame = CGRect(x: textX, y: 45, width: timeWidth, height: 17)
    }

    func configure(_ chapter: VideoChapter, isCurrent: Bool) {
        let accent = ThemeManager.shared.accent
        backgroundColor = isCurrent ? UIColor(white: 1, alpha: 0.12) : .clear
        titleLabel.text = chapter.title
        titleLabel.font = UIFont.systemFont(
            ofSize: 14, weight: isCurrent ? .semibold : .regular
        )
        timeLabel.text = formatTime(chapter.start)
        timeLabel.textColor = isCurrent ? .white : accent
        timeLabel.backgroundColor = accent.withAlphaComponent(isCurrent ? 1 : 0.18)
        if let url = chapter.thumbnailURL.flatMap({ URL(string: $0) }) {
            picture.isHidden = false
            picture.setImage(url: url)
        } else {
            picture.isHidden = true
            picture.cancel()
        }
        setNeedsLayout()
    }
}

/// The chapter list, slid in over the right side of the picture: the video
/// keeps its size and keeps playing underneath. The arrow, a tap outside
/// or a swipe to the right closes it.
final class ChapterPanelView: UIView, UITableViewDataSource {
    private let panel = UIView()
    private let header = UILabel()
    private let closeButton = UIButton(type: .custom)
    private let divider = UIView()
    private let backdrop = UIButton(type: .custom)
    private let table = UITableView(frame: .zero, style: .plain)
    private let chapters: [VideoChapter]
    private var currentIndex: Int
    private let onPick: (Double) -> Void

    private init(
        chapters: [VideoChapter],
        time: Double,
        onPick: @escaping (Double) -> Void
    ) {
        self.chapters = chapters
        currentIndex = chapters.lastIndex { $0.start <= time + 0.5 } ?? 0
        self.onPick = onPick
        super.init(frame: .zero)
        buildPanel()
        buildTable()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    static func show(
        in host: UIView,
        chapters: [VideoChapter],
        time: Double,
        onPick: @escaping (Double) -> Void
    ) {
        host.subviews
            .filter { $0 is ChapterPanelView }
            .forEach { $0.removeFromSuperview() }
        let view = ChapterPanelView(chapters: chapters, time: time, onPick: onPick)
        view.frame = host.bounds
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.addSubview(view)
        view.slideIn()
    }

    /// A chevron pointing the way the panel leaves.
    private static func arrowIcon() -> UIImage {
        let size = CGSize(width: 22, height: 22)
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            UIColor.white.setStroke()
            let path = UIBezierPath()
            path.move(to: CGPoint(x: 8, y: 4.5))
            path.addLine(to: CGPoint(x: 14.5, y: 11))
            path.addLine(to: CGPoint(x: 8, y: 17.5))
            path.lineWidth = 2
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            path.stroke()
        }
        return image.withRenderingMode(.alwaysOriginal)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        backdrop.frame = bounds
        guard panel.transform.isIdentity else {
            return
        }
        let width = min(360, max(250, bounds.width * 0.44))
        let height = bounds.height
        panel.frame = CGRect(x: bounds.width - width, y: 0, width: width, height: height)
        closeButton.frame = CGRect(x: 2, y: 0, width: 44, height: 46)
        header.frame = CGRect(x: 46, y: 0, width: width - 58, height: 46)
        divider.frame = CGRect(x: 0, y: 46, width: width, height: 0.5)
        table.frame = CGRect(x: 0, y: 46.5, width: width, height: height - 46.5)
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        chapters.count
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "chapter", for: indexPath)
        (cell as? ChapterCell)?.configure(
            chapters[indexPath.row], isCurrent: indexPath.row == currentIndex
        )
        return cell
    }

    private func buildPanel() {
        backdrop.backgroundColor = UIColor(white: 0, alpha: 0.25)
        backdrop.addTarget(self, action: #selector(close), for: .touchUpInside)
        addSubview(backdrop)
        panel.backgroundColor = UIColor(white: 0.07, alpha: 0.95)
        panel.layer.cornerRadius = 14
        panel.layer.maskedCorners = [.layerMinXMinYCorner, .layerMinXMaxYCorner]
        panel.clipsToBounds = true
        addSubview(panel)
        header.text = "player.menu.chapters".localized
        header.textColor = .white
        header.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
        closeButton.setImage(Self.arrowIcon(), for: .normal)
        closeButton.addTarget(self, action: #selector(close), for: .touchUpInside)
        closeButton.addTapFeedback()
        divider.backgroundColor = UIColor(white: 1, alpha: 0.14)
        let parts: [UIView] = [header, closeButton, divider, table]
        parts.forEach(panel.addSubview)
        let swipe = UISwipeGestureRecognizer(target: self, action: #selector(close))
        swipe.direction = .right
        panel.addGestureRecognizer(swipe)
    }

    private func buildTable() {
        table.dataSource = self
        table.register(ChapterCell.self, forCellReuseIdentifier: "chapter")
        table.backgroundColor = .clear
        table.separatorStyle = .none
        table.rowHeight = 70
        table.indicatorStyle = .white
        // Its own tap: the player underneath has tap gestures that would
        // otherwise take the touch before the table could select a row.
        let tap = UITapGestureRecognizer(target: self, action: #selector(rowTapped(_:)))
        table.addGestureRecognizer(tap)
    }

    /// Only the position moves: one transform on a single layer stays
    /// smooth on old hardware, where animating layout does not.
    private func slideIn() {
        layoutIfNeeded()
        if chapters.indices.contains(currentIndex) {
            table.scrollToRow(
                at: IndexPath(row: currentIndex, section: 0),
                at: .middle,
                animated: false
            )
        }
        panel.transform = CGAffineTransform(translationX: panel.bounds.width, y: 0)
        backdrop.alpha = 0
        UIView.animate(
            withDuration: 0.34,
            delay: 0,
            usingSpringWithDamping: 0.92,
            initialSpringVelocity: 0.4,
            options: [.allowUserInteraction, .beginFromCurrentState],
            animations: {
                self.panel.transform = .identity
                self.backdrop.alpha = 1
            },
            completion: nil
        )
    }

    /// The list stays open after a pick, as in the YouTube app, and moves
    /// its highlight to the chapter that now plays.
    @objc
    private func rowTapped(_ tap: UITapGestureRecognizer) {
        guard let indexPath = table.indexPathForRow(at: tap.location(in: table)) else {
            return
        }
        onPick(chapters[indexPath.row].start)
        currentIndex = indexPath.row
        table.reloadData()
    }

    @objc
    private func close() {
        UIView.animate(
            withDuration: 0.22,
            delay: 0,
            options: [.curveEaseIn, .beginFromCurrentState],
            animations: {
                self.panel.transform = CGAffineTransform(
                    translationX: self.panel.bounds.width, y: 0
                )
                self.backdrop.alpha = 0
            },
            completion: { _ in
                self.removeFromSuperview()
            }
        )
    }
}
