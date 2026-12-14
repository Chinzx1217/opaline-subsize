import UIKit

// MARK: - Following the newest message, or the reader

extension LiveChatView {
    /// This close to the bottom counts as being there.
    private static let followSlack: CGFloat = 24

    func setupLatestButton() {
        latestButton.titleLabel?.font = UIFont.systemFont(ofSize: 14, weight: .semibold)
        latestButton.setTitleColor(.white, for: .normal)
        latestButton.backgroundColor = ThemeManager.shared.accent
        latestButton.layer.cornerRadius = 20
        latestButton.contentEdgeInsets = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)
        latestButton.isHidden = true
        latestButton.addTarget(self, action: #selector(latestTapped), for: .touchUpInside)
        addSubview(latestButton)
    }

    /// Shown while the reader is away from the newest message; it says so
    /// when more have come in since.
    func updateLatestButton() {
        let isShown = !isFollowing && !rows.isEmpty
        if latestButton.isHidden == isShown {
            latestButton.isHidden = !isShown
        }
        guard isShown else {
            return
        }
        let key = unread > 0 ? "player.liveChat.newMessages" : "player.liveChat.latest"
        let title = "↓  " + key.localized
        if latestButton.title(for: .normal) != title {
            latestButton.setTitle(title, for: .normal)
            placeLatestButton()
        }
    }

    func placeLatestButton() {
        let wanted = latestButton.sizeThatFits(CGSize(width: bounds.width, height: 40))
        let width = min(max(wanted.width, 88), max(88, bounds.width - 16))
        latestButton.frame = CGRect(
            x: ((bounds.width - width) / 2).rounded(),
            y: bounds.height - 50,
            width: width,
            height: 40
        )
    }

    @objc
    private func latestTapped() {
        isFollowing = true
        unread = 0
        updateLatestButton()
        scroll.setContentOffset(CGPoint(x: 0, y: bottomOffset), animated: true)
    }
}

extension LiveChatView: UIScrollViewDelegate {
    /// Only the reader's own scrolling decides whether the chat follows:
    /// the offsets set from here say nothing about where they want to be.
    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard scrollView.isTracking || scrollView.isDragging || scrollView.isDecelerating else {
            return
        }
        let isAtBottom = bottomOffset - scrollView.contentOffset.y < Self.followSlack
        guard isAtBottom != isFollowing else {
            return
        }
        isFollowing = isAtBottom
        if isAtBottom {
            unread = 0
        }
        updateLatestButton()
    }
}
