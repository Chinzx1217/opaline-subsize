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
        composer.onLockedTap = { [weak self] in
            self?.offerWebChat()
        }
        panel.setFooter(composer)
        let hold = UILongPressGestureRecognizer(target: self, action: #selector(chatBoxHeld(_:)))
        composer.addGestureRecognizer(hold)
        liveChat.docked.onHold = { [weak self] message in
            self?.chatMessageHeld(message)
        }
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
        } else if LiveChatOptions.isSendRefused {
            // Says so, and offers YouTube's own chat page instead.
            reason = "player.liveChat.webOffer".localized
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

    /// The params built here need the stream's channel: the watch page's,
    /// else the one the chat's own lookup found.
    private func localChatParams() -> String? {
        let known = [watchPage?.video.channelId, initialVideo.channelId, liveChat.channelId]
        let channelId = known.compactMap { $0 }.first { $0.hasPrefix("UC") }
        guard let channelId, let videoId = liveChat.videoId else {
            return nil
        }
        return InnertubeClient.liveChatSendParams(channelId: channelId, videoId: videoId)
    }

    private func sendChatMessage(_ text: String) {
        guard text.count <= InnertubeClient.liveChatMaxLength else {
            chatComposer?.finishSending(posted: false)
            ToastView.show("player.liveChat.tooLong".localized, in: view, isError: true)
            return
        }
        let videoId = liveChat.videoId
        InnertubeClient.commentWriter.sendLiveChatMessage(
            serverParams: liveChat.sendInfo?.params,
            localParams: localChatParams(),
            text: text
        ) { [weak self] result in
            guard let self, self.liveChat.videoId == videoId else {
                return
            }
            switch result {
            case .failure(let failure):
                self.failChatMessage(failure)
            case .success(let outcome) where !outcome.isSent:
                let reason = outcome.refusal ?? "refused without a reason"
                self.failChatMessage(SignedFailure(reason: reason))
            case .success(let outcome):
                self.chatComposer?.finishSending(posted: true)
                self.showSentMessages(outcome.messages)
            }
        }
    }

    /// The line YouTube answered with, shown at once; with the account's
    /// own picture when the answer left it out. The chat's next page then
    /// brings the full line and replaces this one.
    private func showSentMessages(_ messages: [LiveChatMessage]) {
        let picture = UserProfileStore.shared.avatarURL.flatMap { URL(string: $0) }
        let own = messages.map { message -> LiveChatMessage in
            var mine = message
            mine.avatarURL = message.avatarURL ?? picture
            OwnItems.note(id: message.id, channelId: message.authorChannelId)
            return mine
        }
        liveChat.showOwn(own)
    }

    /// The text stays in the box to try again. What YouTube answered to
    /// each request is shown to be read back, and is in the debug log.
    private func failChatMessage(_ failure: SignedFailure) {
        chatComposer?.finishSending(posted: false)
        showWriteFailure("player.liveChat.sendFailed".localized, failure: failure)
        // Every client answered and refused, the TV one with "precondition
        // failed": the account's token is taken, writing in a chat is not
        // for this client, and the others do not take the token. From now
        // on the box says so.
        let attempts = failure.attempts
        let isTVRefusal = attempts.contains {
            $0.client == .tv && $0.status == 400 && $0.detail.hasPrefix("FAILED_PRECONDITION")
        }
        if isTVRefusal, !attempts.contains(where: { $0.status == 0 }) {
            LiveChatOptions.isSendRefused = true
            updateChatComposer()
        }
    }

    /// The hidden way back: a long press on the locked box forgets the
    /// refusal, and the next message is tried in full again.
    @objc
    private func chatBoxHeld(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began, LiveChatOptions.isSendRefused else {
            return
        }
        LiveChatOptions.isSendRefused = false
        updateChatComposer()
    }

    /// A tap on the box that the TV sign-in cannot write in: YouTube's own
    /// chat page, in a sheet of its own and only when asked for. What it
    /// is gets said first; nothing of it touches the chat shown here.
    private func offerWebChat() {
        guard LiveChatOptions.isSendRefused, !liveChat.isReplay,
              let videoId = liveChat.videoId
        else {
            return
        }
        let alert = UIAlertController(
            title: "player.liveChat.web.title".localized,
            message: "player.liveChat.web.note".localized,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "common.cancel".localized, style: .cancel))
        let open = "player.liveChat.web.open".localized
        alert.addAction(UIAlertAction(title: open, style: .default) { [weak self] _ in
            self?.present(WebChatViewController.sheet(videoId: videoId), animated: true)
        })
        present(alert, animated: true)
    }

    @objc
    private func closeChatTapped() {
        guard presentedSheet == .chat else {
            return
        }
        collapseSheet()
    }
}
