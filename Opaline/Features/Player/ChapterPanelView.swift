import UIKit

/// The chapter list, slid in over the right side of the picture: the video
/// keeps its size and keeps playing underneath. A tap outside closes it.
final class ChapterPanelView: UIView, UITableViewDataSource {
    private let panel = UIView()
    private let header = UILabel()
    private let backdrop = UIButton(type: .custom)
    private let table = UITableView(frame: .zero, style: .plain)
    private let chapters: [VideoChapter]
    private let currentIndex: Int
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

    override func layoutSubviews() {
        super.layoutSubviews()
        backdrop.frame = bounds
        guard panel.transform.isIdentity else {
            return
        }
        let width = min(340, max(220, bounds.width * 0.42))
        panel.frame = CGRect(
            x: bounds.width - width, y: 0, width: width, height: bounds.height
        )
        header.frame = CGRect(x: 16, y: 0, width: width - 32, height: 40)
        table.frame = CGRect(x: 0, y: 40, width: width, height: bounds.height - 40)
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        chapters.count
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "chapter")
            ?? UITableViewCell(style: .subtitle, reuseIdentifier: "chapter")
        let chapter = chapters[indexPath.row]
        let isCurrent = indexPath.row == currentIndex
        cell.backgroundColor = isCurrent
            ? UIColor.white.withAlphaComponent(0.16)
            : .clear
        cell.selectionStyle = .none
        cell.textLabel?.text = chapter.title
        cell.textLabel?.textColor = .white
        cell.textLabel?.numberOfLines = 2
        cell.textLabel?.font = UIFont.systemFont(
            ofSize: 14, weight: isCurrent ? .semibold : .regular
        )
        cell.detailTextLabel?.text = formatTime(chapter.start)
        cell.detailTextLabel?.textColor = UIColor.white.withAlphaComponent(0.65)
        cell.detailTextLabel?.font = UIFont.monospacedDigitSystemFont(
            ofSize: 12, weight: .regular
        )
        return cell
    }

    private func buildPanel() {
        backdrop.addTarget(self, action: #selector(close), for: .touchUpInside)
        addSubview(backdrop)
        panel.backgroundColor = UIColor.black.withAlphaComponent(0.86)
        addSubview(panel)
        header.text = "player.menu.chapters".localized
        header.textColor = UIColor.white.withAlphaComponent(0.7)
        header.font = UIFont.systemFont(ofSize: 13, weight: .semibold)
        panel.addSubview(header)
        table.dataSource = self
        table.backgroundColor = .clear
        table.separatorColor = UIColor.white.withAlphaComponent(0.12)
        table.rowHeight = 54
        table.indicatorStyle = .white
        table.tableFooterView = UIView()
        panel.addSubview(table)
        // Its own tap: the player underneath has tap gestures that would
        // otherwise take the touch before the table could select a row.
        let tap = UITapGestureRecognizer(target: self, action: #selector(rowTapped(_:)))
        table.addGestureRecognizer(tap)
    }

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
        UIView.animate(withDuration: 0.22) {
            self.panel.transform = .identity
        }
    }

    @objc
    private func rowTapped(_ tap: UITapGestureRecognizer) {
        guard let indexPath = table.indexPathForRow(at: tap.location(in: table)) else {
            return
        }
        onPick(chapters[indexPath.row].start)
        close()
    }

    @objc
    private func close() {
        UIView.animate(
            withDuration: 0.18,
            animations: {
                self.panel.transform = CGAffineTransform(
                    translationX: self.panel.bounds.width, y: 0
                )
            },
            completion: { _ in
                self.removeFromSuperview()
            }
        )
    }
}
