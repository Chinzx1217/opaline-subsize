import AVKit
import UIKit

/// The subtitle track as a list: every line with its time, tap to jump.
final class TranscriptViewController: UITableViewController {
    private let cues: [SubtitleCue]
    private let onPick: (Double) -> Void

    init(cues: [SubtitleCue], onPick: @escaping (Double) -> Void) {
        self.cues = cues
        self.onPick = onPick
        super.init(style: .plain)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("Not implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "player.menu.transcript".localized
        tableView.backgroundColor = ThemeManager.shared.surface
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "line")
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .done,
            target: self,
            action: #selector(doneTapped)
        )
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        cues.count
    }

    override func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "line", for: indexPath)
        let cue = cues[indexPath.row]
        let total = Int(cue.start)
        let stamp = String(format: "%d:%02d", total / 60, total % 60)
        cell.textLabel?.numberOfLines = 0
        cell.textLabel?.text = stamp + "  " + cue.text
        cell.textLabel?.textColor = ThemeManager.shared.primaryText
        cell.backgroundColor = ThemeManager.shared.surface
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        onPick(cues[indexPath.row].start)
    }

    @objc
    private func doneTapped() {
        dismiss(animated: true)
    }
}

// MARK: - Transcript and AirPlay rows of the player's settings menu

extension WatchViewController {
    func transcriptMenuItems() -> [PlayerMenuItem] {
        guard !captionTracks.isEmpty, !isPlayerFullscreen else {
            return []
        }
        let title = "player.menu.transcript".localized
        let item = PlayerMenuItem(title: title) { [weak self] in
            self?.showTranscript()
        }
        return [item]
    }

    func airPlayMenuItem() -> PlayerMenuItem {
        PlayerMenuItem(title: "AirPlay") { [weak self] in
            self?.showAirPlayPicker()
        }
    }

    /// The lines on screen when subtitles are on, else the first track.
    private func showTranscript() {
        let shown = videoPlayerView?.subtitleCues ?? []
        if !shown.isEmpty {
            presentTranscript(shown)
            return
        }
        guard let track = captionTracks.first else {
            return
        }
        SubtitleService.shared.load(track: track) { [weak self] cues in
            self?.presentTranscript(cues)
        }
    }

    private func presentTranscript(_ cues: [SubtitleCue]) {
        guard !cues.isEmpty else {
            return
        }
        let list = TranscriptViewController(cues: cues) { [weak self] time in
            self?.seekPlayer(to: time)
        }
        let nav = UINavigationController(rootViewController: list)
        nav.modalPresentationStyle = .formSheet
        present(nav, animated: true)
    }

    /// The system's route list, opened through a route picker kept out of
    /// sight: the player has no room for one more button.
    private func showAirPlayPicker() {
        let tag = 904_100
        let picker = view.viewWithTag(tag) as? AVRoutePickerView
            ?? AVRoutePickerView(frame: CGRect(x: 0, y: 0, width: 1, height: 1))
        if picker.superview == nil {
            picker.tag = tag
            picker.alpha = 0.02
            view.addSubview(picker)
        }
        let button = picker.subviews.compactMap { $0 as? UIButton }.first
        button?.sendActions(for: .touchUpInside)
    }
}
