import UIKit

// MARK: - Where the chat sits, and keeping up with the settings

extension LiveChatView {
    /// Everything the look depends on, the theme included: the rows are
    /// drawn again when it changes, so Settings apply to the open video.
    private var wantedSignature: String {
        "\(LiveChatOptions.signature) \(ThemeManager.shared.isDark)"
    }

    /// The chat in the panel beside or under the video; called on the
    /// player's ticks.
    func refreshLook() {
        let current = wantedSignature
        guard signature != current else {
            return
        }
        signature = current
        rebuild()
    }

    /// Puts the chat over the picture, on the side and in the look chosen
    /// in Settings; called again on the player's ticks, so it follows a
    /// rebuilt player and a changed setting.
    func place(in playerView: VideoPlayerView) {
        if superview !== playerView {
            removeFromSuperview()
            translatesAutoresizingMaskIntoConstraints = false
            playerView.insertSubview(self, belowSubview: playerView.controlsView)
            placed = []
        }
        let current = wantedSignature
        if signature != current || placed.isEmpty {
            signature = current
            NSLayoutConstraint.deactivate(placed)
            placed = placement(in: playerView)
            NSLayoutConstraint.activate(placed)
            rebuild()
        }
        updateEdges(in: playerView)
    }

    /// Clear of the buttons along the top and of the seek bar, at the size
    /// the controls are drawn; under the title and the clock in fullscreen.
    private func updateEdges(in playerView: VideoPlayerView) {
        let scale = playerView.extras.controlScale
        let top = (playerView.isFullscreen ? 28 + 58 * scale : 28 + 36 * scale).rounded()
        let bottom = -(44 + 36 * scale).rounded()
        if topEdge?.constant != top {
            topEdge?.constant = top
        }
        if bottomEdge?.constant != bottom {
            bottomEdge?.constant = bottom
        }
    }

    private func placement(in playerView: VideoPlayerView) -> [NSLayoutConstraint] {
        let share = CGFloat(LiveChatOptions.width)
        let width = widthAnchor.constraint(equalTo: playerView.widthAnchor, multiplier: share)
        width.priority = .defaultHigh
        let guide = playerView.controlsView.safeAreaLayoutGuide
        let side = LiveChatOptions.isLeft
            ? leadingAnchor.constraint(equalTo: guide.leadingAnchor, constant: 12)
            : trailingAnchor.constraint(equalTo: guide.trailingAnchor, constant: -12)
        let top = topAnchor.constraint(equalTo: guide.topAnchor, constant: 64)
        let bottom = bottomAnchor.constraint(equalTo: guide.bottomAnchor, constant: -80)
        // A very short player has no room between the two rows of
        // controls; the chat then gives way instead of the layout.
        bottom.priority = UILayoutPriority(999)
        topEdge = top
        bottomEdge = bottom
        return [width, widthAnchor.constraint(greaterThanOrEqualToConstant: 200), top, bottom, side]
    }
}
