import UIKit

// MARK: - Comments beside a fullscreen video, and the page's comments row

extension WatchViewController {
    private var fullscreenComments: FullscreenCommentsView? {
        view.window?.subviews
            .compactMap { $0 as? FullscreenCommentsView }
            .first
    }

    func wireFullscreenExtras(_ playerView: VideoPlayerView) {
        playerView.extras.onMinimize = { [weak self] in
            self?.minimizePlayer()
        }
        playerView.extras.onComments = { [weak self] in
            self?.toggleFullscreenComments()
        }
    }

    /// The same comments panel the page uses, lent to the side of the
    /// fullscreen picture and handed back when it closes.
    func toggleFullscreenComments() {
        if let open = fullscreenComments {
            open.close()
            return
        }
        guard let window = view.window, videoPlayerView?.isFullscreen == true else {
            return
        }
        dropSheetNow()
        commentsPanel.removeFromSuperview()
        commentsTableView.reloadData()
        let panel = FullscreenCommentsView(
            content: commentsPanel,
            isLeft: PanelSide.commentsOnLeft
        ) { [weak self] in
            self?.takeBackCommentsPanel()
        }
        panel.frame = window.bounds
        panel.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        window.addSubview(panel)
        panel.slideIn()
    }

    func closeFullscreenComments() {
        fullscreenComments?.removeNow()
    }

    private func takeBackCommentsPanel() {
        commentsPanel.removeFromSuperview()
        commentsPanel.translatesAutoresizingMaskIntoConstraints = false
        commentsPanel.isHidden = true
    }

    /// One touch area over the whole comments section of the page — title
    /// row, the gap under it and the preview card — so a tap anywhere on it
    /// opens the comments.
    func addCommentsTapArea() {
        let area = UIControl()
        area.translatesAutoresizingMaskIntoConstraints = false
        area.addTarget(self, action: #selector(expandComments), for: .touchUpInside)
        contentView.addSubview(area)
        let header = commentsHeaderStack
        let card = commentsStackView
        NSLayoutConstraint.activate([
            area.topAnchor.constraint(equalTo: header.topAnchor, constant: -10),
            area.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            area.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            area.bottomAnchor.constraint(equalTo: card.bottomAnchor)
        ])
    }
}
