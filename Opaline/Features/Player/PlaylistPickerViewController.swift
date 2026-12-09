import UIKit

/// "Save to": every playlist with a tick on the ones the video is already
/// in. A tap adds or removes it and the list stays open, so several can be
/// changed in one go.
final class PlaylistPickerViewController: UITableViewController {
    private static let cellId = "playlist"

    private var options: [PlaylistAddOption]
    private let onToggle: (PlaylistAddOption) -> Void

    init(options: [PlaylistAddOption], onToggle: @escaping (PlaylistAddOption) -> Void) {
        self.options = options
        self.onToggle = onToggle
        super.init(style: .plain)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        let theme = ThemeManager.shared
        title = "player.action.saveTo".localized
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .done,
            target: self,
            action: #selector(doneTapped)
        )
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: Self.cellId)
        tableView.rowHeight = 50
        tableView.backgroundColor = theme.surface
        tableView.separatorColor = theme.separator
        tableView.tableFooterView = UIView()
        tableView.tintColor = theme.accent
    }

    /// The server answered: ticks follow, and rows take taps again.
    func update(_ options: [PlaylistAddOption]) {
        self.options = options
        tableView.isUserInteractionEnabled = true
        tableView.reloadData()
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        options.count
    }

    override func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: Self.cellId, for: indexPath)
        let option = options[indexPath.row]
        let theme = ThemeManager.shared
        cell.textLabel?.text = option.title
        cell.textLabel?.textColor = theme.primaryText
        cell.backgroundColor = theme.surface
        cell.accessoryType = option.isAdded ? .checkmark : .none
        return cell
    }

    /// One change at a time: the rows wait for the answer.
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        tableView.isUserInteractionEnabled = false
        onToggle(options[indexPath.row])
    }

    @objc
    private func doneTapped() {
        dismiss(animated: true)
    }
}
