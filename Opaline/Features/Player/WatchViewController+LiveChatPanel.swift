import UIKit

// MARK: - The chat as a panel on the page, and writing in it

extension WatchViewController {
    /// The box a chat message is written in, docked under the chat.
    var chatComposer: CommentComposerBar? {
        liveChat.loadedPanel?.footer as? CommentComposerBar
    }

    /// Built on first use and kept, like the queue's.
    private var chatPanel: PlayerSheetView {
        if let panel = liveChat.loadedPanel {
            return panel
        }
        let panel = PlayerSheetView(list: liveChat.docked)
        makeSheetDraggable(panel)
        let close = UIButton(type: .system)
        close.setImage(CommentComposerBar.closeIcon(), for: .normal)
        close.accessibilityLabel = "common.close".localized
        close.addTarget(self, action: #selector(closeChatTapped), for: .touchUpInside)
        close.widthAnchor.constraint(equalToConstant: 44).isActive = true
        close.heightAnchor.constraint(equalToConstant: 40).isActive = true
        panel.setTitleButtons([close])
        let composer = CommentComposerBar()
        composer.keepsKeyboard = true
        composer.onSend = { [weak self] text, _ in
            self?.sendChatMessage(text)
        }
        panel.setFooter(composer)
        liveChat.loadedPanel = panel
        return panel
    }

    /// The panel takes the place the comments panel would: under the
    /// player, or the sidebar. Its box can be written in for a stream that
    /// is live; in fullscreen there is no panel and so no box.
    func showChatSheet() {
        let panel = chatPanel
        let title = liveChat.isReplay ? "player.liveChat.replay" : "settings.section.liveChat"
        panel.titleLabel.text = title.localized
        panel.applyTheme(ThemeManager.shared)
        updateChatComposer()
        presentSheet(.chat, content: panel)
    }

    /// Says in the box why it cannot be written in, when it cannot: a
    /// replay, no account, or the reason YouTube gives this account.
    private func updateChatComposer() {
        var reason: String?
        if liveChat.isReplay {
            reason = "player.liveChat.replayLocked".localized
        } else if !OAuthClient.shared.isSignedIn {
            reason = "player.liveChat.signIn".localized
        } else {
            reason = liveChat.sendInfo?.restriction
            askChatSendInfo()
        }
        chatComposer?.setLocked(reason: reason, hint: "player.liveChat.placeholder".localized)
    }

    /// Once per video: whether the signed-in account may write here, and
    /// with which params.
    private func askChatSendInfo() {
        guard liveChat.sendInfo == nil, !liveChat.isAskingSendInfo,
              let token = liveChat.startToken, let videoId = liveChat.videoId
        else {
            return
        }
        liveChat.isAskingSendInfo = true
        let writer = InnertubeClient.commentWriter
        writer.fetchLiveChatSendInfo(continuation: token) { [weak self] info in
            guard let self, self.liveChat.videoId == videoId else {
                return
            }
            self.liveChat.isAskingSendInfo = false
            self.liveChat.sendInfo = info ?? LiveChatSendInfo()
            self.updateChatComposer()
        }
    }

    private func chatSendParams() -> String? {
        if let params = liveChat.sendInfo?.params {
            return params
        }
        let channelId = watchPage?.video.channelId ?? initialVideo.channelId
        guard let channelId, channelId.hasPrefix("UC"), let videoId = liveChat.videoId else {
            return nil
        }
        return InnertubeClient.liveChatSendParams(channelId: channelId, videoId: videoId)
    }

    private func sendChatMessage(_ text: String) {
        guard text.count <= InnertubeClient.liveChatMaxLength else {
            failChatMessage("player.liveChat.tooLong".localized)
            return
        }
        guard let params = chatSendParams() else {
            failChatMessage(nil)
            return
        }
        let videoId = liveChat.videoId
        InnertubeClient.commentWriter.sendLiveChatMessage(
            params: params,
            text: text
        ) { [weak self] result in
            guard let self, self.liveChat.videoId == videoId else {
                return
            }
            guard case .success(let outcome) = result, outcome.isSent else {
                self.failChatMessage((try? result.get())?.refusal)
                return
            }
            self.chatComposer?.finishSending(posted: true)
            self.liveChat.show(outcome.messages)
        }
    }

    /// The text stays in the box to try again; `reason` is YouTube's own
    /// when it gave one.
    private func failChatMessage(_ reason: String?) {
        chatComposer?.finishSending(posted: false)
        let text = reason ?? "player.liveChat.sendFailed".localized
        ToastView.show(text, in: view, isError: true)
    }

    @objc
    private func closeChatTapped() {
        guard presentedSheet == .chat else {
            return
        }
        collapseSheet()
    }
}
