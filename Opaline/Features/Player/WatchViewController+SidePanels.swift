import AVFoundation
import UIKit

// MARK: - Panels beside a fullscreen video, and the page's tap areas

extension WatchViewController {
    var openSidePanel: FullscreenSidePanel? {
        view.window?.subviews
            .compactMap { $0 as? FullscreenSidePanel }
            .first
    }

    func wireFullscreenExtras(_ playerView: VideoPlayerView) {
        playerView.extras.onMinimize = { [weak self] in
            self?.minimizeFromFullscreen()
        }
        playerView.extras.onComments = { [weak self] in
            self?.toggleFullscreenComments()
        }
        playerView.extras.onTitle = { [weak self] in
            self?.toggleFullscreenInfo()
        }
    }

    /// The arrow goes straight to the mini player: out of fullscreen with
    /// no stop on the page in between.
    private func minimizeFromFullscreen() {
        if let playerView = videoPlayerView, playerView.isFullscreen {
            if UIDevice.current.userInterfaceIdiom == .pad {
                exitFullscreen(playerView: playerView, animated: false)
            } else {
                exitFullscreenIfNeeded()
            }
        }
        minimizePlayer()
    }

    /// The same comments panel the page uses, lent to the side of the
    /// fullscreen picture and handed back when it closes.
    func toggleFullscreenComments() {
        if closeSidePanel(showing: commentsPanel) {
            return
        }
        dropSheetNow()
        commentsPanel.removeFromSuperview()
        lendCommentsPanel()
        showSidePanel(commentsPanel) { [weak self] in
            self?.takeBackCommentsPanel()
        }
    }

    /// Out of the page and into a panel over the window.
    func lendCommentsPanel() {
        commentsPanel.setHeaderTrailingInset(56)
        commentsTableView.contentInset.bottom = 0
        commentsTableView.scrollIndicatorInsets.bottom = 0
        commentsTableView.reloadData()
    }

    /// Title, views and date, channel and the whole description.
    func toggleFullscreenInfo() {
        if let open = openSidePanel, open.content is VideoInfoPanelView {
            open.close()
            return
        }
        let channel = [channelNameLabel.text, channelMetaLabel.text]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
        let info = VideoInfoPanelView(
            title: titleLabel.text ?? initialVideo.title,
            details: [metaLabel.text ?? "", channel],
            description: descriptionText
        )
        showSidePanel(info) {}
    }

    func closeFullscreenComments() {
        openSidePanel?.removeNow()
    }

    /// True when the panel on screen was this one, and is now closing.
    private func closeSidePanel(showing content: UIView) -> Bool {
        guard let open = openSidePanel, open.content === content else {
            return false
        }
        open.close()
        return true
    }

    /// `full`: over the whole window, also from the page (the comments'
    /// full-screen button in landscape).
    func showSidePanel(
        _ content: UIView,
        full: Bool = false,
        onClosed: @escaping () -> Void
    ) {
        guard let window = view.window, full || videoPlayerView?.isFullscreen == true else {
            return
        }
        openSidePanel?.removeNow()
        let panel = FullscreenSidePanel(
            content: content,
            isLeft: PanelSide.commentsOnLeft,
            onClosed: onClosed
        )
        panel.isFull = full
        if content === commentsPanel, videoPlayerView?.isFullscreen == true {
            panel.playerView = videoPlayerView
            let size = videoPlayerView?.player?.currentItem?.presentationSize ?? .zero
            if size.width > 0, size.height > 0 {
                panel.videoAspect = size.height / size.width
            }
        }
        panel.frame = window.bounds
        panel.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        window.addSubview(panel)
        panel.slideIn()
    }

    func takeBackCommentsPanel() {
        commentsPanel.setHeaderTrailingInset(16)
        setCommentsTextScale(full: false)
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

    /// A tap on the page's title, or the line under it, opens and closes
    /// the description, the same as its "More" button.
    func addDescriptionTaps() {
        for label in [titleLabel, metaLabel] {
            label.isUserInteractionEnabled = true
            label.addGestureRecognizer(
                UITapGestureRecognizer(target: self, action: #selector(toggleDescription))
            )
        }
    }

    /// The watch page does not always carry the subscriber count; the
    /// channel itself does.
    ///
    /// Not while the video is starting: the channel's page is a large
    /// answer to read, and the count can wait until the picture moves.
    func fetchSubscriberCount(channelId: String, attempt: Int = 0) {
        let videoId = initialVideo.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
            guard let self, self.initialVideo.id == videoId,
                  self.channelMetaLabel.text?.isEmpty != false
            else {
                return
            }
            let played = self.videoPlayerView?.player?.currentTime().seconds ?? 0
            if played.isFinite, played < 1, attempt < 3 {
                self.fetchSubscriberCount(channelId: channelId, attempt: attempt + 1)
            } else {
                self.loadSubscriberCount(channelId: channelId)
            }
        }
    }

    private func loadSubscriberCount(channelId: String) {
        let videoId = initialVideo.id
        channelInfoStore.fetch(channelId: channelId) { [weak self] result in
            DispatchQueue.main.async {
                guard let self,
                      self.initialVideo.id == videoId,
                      case let .success(info) = result,
                      let count = info.subscriberCountText,
                      self.channelMetaLabel.text?.isEmpty != false
                else {
                    return
                }
                self.channelMetaLabel.text = count
            }
        }
    }
}
