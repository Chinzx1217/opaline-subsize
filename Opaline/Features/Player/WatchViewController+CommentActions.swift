import UIKit

// MARK: - Liking, disliking, replying to and writing comments

extension WatchViewController {
    private static func pencilIcon() -> UIImage {
        let size = CGSize(width: 22, height: 22)
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            UIColor.black.setStroke()
            let body = UIBezierPath()
            body.move(to: CGPoint(x: 4.5, y: 17.5))
            body.addLine(to: CGPoint(x: 5.5, y: 13.5))
            body.addLine(to: CGPoint(x: 15, y: 4))
            body.addLine(to: CGPoint(x: 18, y: 7))
            body.addLine(to: CGPoint(x: 8.5, y: 16.5))
            body.close()
            body.lineWidth = 1.8
            body.lineJoinStyle = .round
            body.stroke()
        }
        return image.withRenderingMode(.alwaysTemplate)
    }

    /// Four corners pointing out (to full screen) or in (back).
    private static func expandIcon(isFull: Bool) -> UIImage {
        let size = CGSize(width: 22, height: 22)
        let corners: [(CGFloat, CGFloat)] = [(1, 1), (-1, 1), (1, -1), (-1, -1)]
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            UIColor.black.setStroke()
            let path = UIBezierPath()
            let out: CGFloat = isFull ? 8 : 3
            let mid: CGFloat = isFull ? 3 : 8
            for (x, y) in corners {
                let corner = CGPoint(x: 11 - 8 * x, y: 11 - 8 * y)
                let tip = CGPoint(x: corner.x + (out - 3) * x, y: corner.y + (out - 3) * y)
                path.move(to: CGPoint(x: tip.x + mid * x, y: tip.y))
                path.addLine(to: tip)
                path.addLine(to: CGPoint(x: tip.x, y: tip.y + mid * y))
            }
            path.lineWidth = 2
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            path.stroke()
        }
        return image.withRenderingMode(.alwaysTemplate)
    }

    /// Called once from `setupCommentsPanel`: the write and full-screen
    /// buttons on the title line, a tap on the header for full screen, and
    /// the "Add a comment" bar over the list.
    func setupCommentActions() {
        let write = UIButton(type: .system)
        write.setImage(Self.pencilIcon(), for: .normal)
        write.addTarget(self, action: #selector(writeCommentTapped), for: .touchUpInside)
        let expand = UIButton(type: .system)
        expand.setImage(Self.expandIcon(isFull: false), for: .normal)
        expand.addTarget(self, action: #selector(toggleCommentsFull), for: .touchUpInside)
        expand.tag = Self.expandButtonTag
        for button in [write, expand] {
            button.tintColor = ThemeManager.shared.primaryText
            button.widthAnchor.constraint(equalToConstant: 30).isActive = true
        }
        commentsPanel.setTitleButtons([write, expand])
        let tap = UITapGestureRecognizer(target: self, action: #selector(toggleCommentsFull))
        commentsPanel.titleLabel.isUserInteractionEnabled = true
        commentsPanel.titleLabel.addGestureRecognizer(tap)
        commentsTableView.tableHeaderView = AddCommentBar { [weak self] in
            self?.writeCommentTapped()
        }
    }

    /// Bigger text and tighter margins while the list fills the screen.
    func setCommentsTextScale(full: Bool) {
        let scale: CGFloat = full ? 1.18 : 1
        let button = commentsPanel.viewWithTag(Self.expandButtonTag) as? UIButton
        button?.setImage(Self.expandIcon(isFull: full), for: .normal)
        guard CommentTextScale.current != scale else {
            return
        }
        CommentTextScale.current = scale
        commentHeightCache = [:]
        commentsTableView.reloadData()
    }

    /// The panel's full-screen button: beside a fullscreen video the panel
    /// widens over it; on the page it rises over the player (upright) or
    /// covers the whole window (landscape).
    @objc
    func toggleCommentsFull() {
        if let side = openSidePanel, side.content === commentsPanel {
            if side.isFull, videoPlayerView?.isFullscreen != true {
                side.removeNow()
                expandComments()
                return
            }
            side.setFull(!side.isFull)
            setCommentsTextScale(full: side.isFull)
            return
        }
        guard isCommentsExpanded else {
            return
        }
        guard sheetSlot.isLandscape else {
            animateSheet(toExpandedDetent: !isSheetDetentExpanded)
            return
        }
        dropSheetNow()
        commentsPanel.removeFromSuperview()
        lendCommentsPanel()
        showSidePanel(commentsPanel, full: true) { [weak self] in
            self?.takeBackCommentsPanel()
        }
        setCommentsTextScale(full: true)
    }

    func handleCommentAction(_ action: CommentUserAction, comment: Comment) {
        guard OAuthClient.shared.isSignedIn else {
            showCommentToast("player.comments.signIn".localized, isError: true)
            return
        }
        switch action {
        case .like:
            vote(on: comment, target: .like)
        case .dislike:
            vote(on: comment, target: .dislike)
        case .reply:
            composeComment(replyingTo: comment)
        }
    }

    @objc
    func writeCommentTapped() {
        guard OAuthClient.shared.isSignedIn else {
            showCommentToast("player.comments.signIn".localized, isError: true)
            return
        }
        composeComment(replyingTo: nil)
    }
}

// MARK: - Sending

private extension WatchViewController {
    static let expandButtonTag = 41_017

    /// Tapping the thumb that is already lit takes the vote back.
    func vote(on comment: Comment, target: CommentVote) {
        let previous = CommentVoteStore.votes[comment.id]
        let undo: CommentVote = target == .like ? .unlike : .undislike
        let send = previous == target ? undo : target
        CommentVoteStore.votes[comment.id] = previous == target ? nil : target
        refreshVisibleComments()
        InnertubeClient.commentWriter.voteComment(
            videoId: initialVideo.id,
            commentId: comment.id,
            vote: send
        ) { [weak self] result in
            guard case .failure = result else {
                return
            }
            CommentVoteStore.votes[comment.id] = previous
            self?.refreshVisibleComments()
            self?.showCommentToast("player.comments.actionFailed".localized, isError: true)
        }
    }

    func refreshVisibleComments() {
        let rows = commentsTableView.indexPathsForVisibleRows ?? []
        commentsTableView.reloadRows(at: rows, with: .none)
    }

    func composeComment(replyingTo comment: Comment?) {
        let title = comment.map {
            "player.comments.replyTo".localized(with: $0.authorName)
        } ?? "player.comments.add".localized
        let alert = UIAlertController(title: title, message: nil, preferredStyle: .alert)
        alert.addTextField { field in
            field.placeholder = "player.comments.placeholder".localized
            field.autocapitalizationType = .sentences
            // A reply to a reply names who it answers, as YouTube does.
            if let comment, comment.id.contains(".") {
                let name = comment.authorName
                field.text = (name.hasPrefix("@") ? name : "@" + name) + " "
            }
        }
        alert.addAction(UIAlertAction(title: "common.cancel".localized, style: .cancel))
        let sendTitle = "player.comments.send".localized
        let send = UIAlertAction(title: sendTitle, style: .default) { [weak self, weak alert] _ in
            let raw = alert?.textFields?.first?.text ?? ""
            let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else {
                return
            }
            self?.send(text, replyingTo: comment)
        }
        alert.addAction(send)
        alert.preferredAction = send
        present(alert, animated: true)
    }

    func send(_ text: String, replyingTo comment: Comment?) {
        let writer = InnertubeClient.commentWriter
        let done: (Result<Void, Error>) -> Void = { [weak self] result in
            guard case .success = result else {
                self?.showCommentToast("player.comments.postFailed".localized, isError: true)
                return
            }
            self?.insertPostedComment(text, replyingTo: comment)
            let key = comment == nil ? "player.comments.posted" : "player.comments.replied"
            self?.showCommentToast(key.localized, isError: false)
        }
        if let comment {
            writer.postReply(
                videoId: initialVideo.id,
                commentId: comment.id,
                text: text,
                completion: done
            )
        } else {
            writer.postComment(videoId: initialVideo.id, text: text, completion: done)
        }
    }

    /// Shown at once, before YouTube's list would carry it: on top for a
    /// comment, under its thread for a reply.
    func insertPostedComment(_ text: String, replyingTo parent: Comment?) {
        let mine = Comment(
            id: "local-\(Date().timeIntervalSince1970)",
            authorName: UserProfileStore.shared.displayName ?? "player.comments.you".localized,
            authorChannelId: nil,
            authorAvatarURL: nil,
            content: text,
            publishedTime: "player.comments.justNow".localized,
            likeCount: nil,
            replyCount: nil,
            isPinned: false,
            replyContinuation: nil
        )
        guard let parent else {
            commentThreads.insert(CommentThread(comment: mine), at: 0)
            renderComments()
            return
        }
        let parentId = parent.id.split(separator: ".").first.map(String.init) ?? parent.id
        guard let index = commentThreads.firstIndex(where: { $0.comment.id == parentId }) else {
            return
        }
        let needsLoad = commentThreads[index].replies.isEmpty
            && commentThreads[index].repliesContinuation != nil
        commentThreads[index].replies.append(mine)
        commentThreads[index].isExpanded = true
        renderComments()
        if needsLoad {
            loadReplies(at: index)
        }
    }

    /// Over whatever shows the comments: the window while a panel is lent
    /// out to it, otherwise the page.
    func showCommentToast(_ text: String, isError: Bool) {
        let host: UIView = openSidePanel ?? view
        ToastView.show(text, in: host, isError: isError)
    }
}

/// "Add a comment…" over the list: the same thing as the pencil button,
/// where people look for it.
private final class AddCommentBar: UIView {
    private let field = UIButton(type: .custom)
    private let onTap: () -> Void

    init(onTap: @escaping () -> Void) {
        self.onTap = onTap
        super.init(frame: CGRect(x: 0, y: 0, width: 320, height: 48))
        let theme = ThemeManager.shared
        field.setTitle("player.comments.placeholder".localized, for: .normal)
        field.setTitleColor(theme.secondaryText, for: .normal)
        field.titleLabel?.font = UIFont.systemFont(ofSize: 14)
        field.contentHorizontalAlignment = .left
        field.contentEdgeInsets = UIEdgeInsets(top: 0, left: 14, bottom: 0, right: 14)
        field.backgroundColor = theme.primaryText.withAlphaComponent(0.08)
        field.layer.cornerRadius = 16
        field.addTarget(self, action: #selector(tapped), for: .touchUpInside)
        field.frame = CGRect(x: 16, y: 6, width: 288, height: 34)
        field.autoresizingMask = [.flexibleWidth]
        addSubview(field)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("Not implemented")
    }

    @objc
    private func tapped() {
        onTap()
    }
}
