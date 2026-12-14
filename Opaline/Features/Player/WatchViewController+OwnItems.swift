import UIKit

// MARK: - Press and hold one's own chat message or comment: delete it

extension WatchViewController {
    /// Called once with the comments list: a long press on a comment or a
    /// reply the account wrote offers to delete it. Other rows do nothing.
    func addCommentHold() {
        let hold = UILongPressGestureRecognizer(target: self, action: #selector(commentHeld(_:)))
        commentsTableView.addGestureRecognizer(hold)
    }

    /// A message of the chat panel was pressed and held.
    func chatMessageHeld(_ message: LiveChatMessage) {
        // A sign-in YouTube takes no chat writes from cannot delete either.
        guard !liveChat.isReplay, !LiveChatOptions.isSendRefused,
              OwnItems.isMine(id: message.id, authorChannelId: message.authorChannelId)
        else {
            return
        }
        confirmDelete("player.delete.confirmChat".localized) { [weak self] in
            self?.deleteChatMessage(message)
        }
    }

    /// A write YouTube refused, with what it answered — every request
    /// tried, its HTTP status and YouTube's own words — so it can be read
    /// back; a toast would be gone before that. The same lines are in the
    /// debug log.
    func showWriteFailure(_ title: String, failure: SignedFailure) {
        let alert = UIAlertController(
            title: title,
            message: failure.summary,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "common.ok".localized, style: .cancel))
        present(alert, animated: true)
    }

    private func confirmDelete(_ question: String, then delete: @escaping () -> Void) {
        let alert = UIAlertController(title: question, message: nil, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "common.cancel".localized, style: .cancel))
        let title = "common.delete".localized
        alert.addAction(UIAlertAction(title: title, style: .destructive) { _ in
            delete()
        })
        present(alert, animated: true)
    }

    private func deleteChatMessage(_ message: LiveChatMessage) {
        guard let params = message.menuParams else {
            let failure = SignedFailure(reason: "the message carries no menu to ask for a delete")
            showWriteFailure("player.delete.failed".localized, failure: failure)
            return
        }
        let videoId = liveChat.videoId
        let writer = InnertubeClient.commentWriter
        writer.deleteLiveChatMessage(menuParams: params) { [weak self] result in
            guard let self else {
                return
            }
            if case .failure(let failure) = result {
                self.showWriteFailure("player.delete.failed".localized, failure: failure)
                return
            }
            if self.liveChat.videoId == videoId {
                self.liveChat.remove(id: message.id)
            }
            ToastView.show("player.delete.done".localized, in: self.view)
        }
    }

    private func deleteComment(_ comment: Comment) {
        InnertubeClient.commentWriter.deleteComment(
            videoId: initialVideo.id,
            commentId: comment.id
        ) { [weak self] result in
            guard let self else {
                return
            }
            if case .failure(let failure) = result {
                self.showWriteFailure("player.delete.failed".localized, failure: failure)
                return
            }
            self.removeComment(id: comment.id)
            ToastView.show("player.delete.done".localized, in: self.view)
        }
    }

    /// Gone from the list at once: a comment with its whole thread, a
    /// reply from under its comment.
    private func removeComment(id: String) {
        if let index = commentThreads.firstIndex(where: { $0.comment.id == id }) {
            commentThreads.remove(at: index)
        } else {
            for index in commentThreads.indices {
                commentThreads[index].replies.removeAll { $0.id == id }
            }
        }
        commentHeightCache[id] = nil
        renderComments()
    }

    @objc
    private func commentHeld(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began else {
            return
        }
        let point = gesture.location(in: commentsTableView)
        guard let indexPath = commentsTableView.indexPathForRow(at: point) else {
            return
        }
        var held: Comment?
        switch commentRows[safe: indexPath.row] {
        case .comment(let comment), .reply(let comment):
            held = comment
        default:
            break
        }
        guard let comment = held,
              OwnItems.isMine(id: comment.id, authorChannelId: comment.authorChannelId)
        else {
            return
        }
        confirmDelete("player.delete.confirmComment".localized) { [weak self] in
            self?.deleteComment(comment)
        }
    }
}
