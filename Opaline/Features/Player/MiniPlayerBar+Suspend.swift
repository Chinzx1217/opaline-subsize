import AVFoundation
import UIKit

// MARK: - Out of the way while Shorts are on screen

extension MiniPlayerBar {
    /// The mini player on screen, if there is one.
    static weak var current: MiniPlayerBar?
    /// The player panel: the small picture of the mini player is this
    /// panel's own view scaled down, so it has to be hidden with the bar.
    static weak var panel: PlayerPanelViewController?
    private static var isSuspended = false
    private static var wasPlaying = false

    /// Shorts take the whole screen and the sound: the video that was open
    /// — mini player or full page — is hidden and paused while they show,
    /// and comes back, playing again if it was, once they are left.
    static func setSuspended(_ suspended: Bool) {
        guard let panel else {
            isSuspended = false
            return
        }
        let player = panel.watchVC.videoPlayerView?.player
        if suspended {
            guard !isSuspended else {
                return
            }
            isSuspended = true
            wasPlaying = (player?.rate ?? 0) != 0
            player?.pause()
            panel.watchVC.exitFullscreenIfNeeded()
            panel.view.isHidden = true
            panel.miniBar?.isHidden = true
        } else if isSuspended {
            isSuspended = false
            panel.view.isHidden = false
            panel.miniBar?.isHidden = panel.isExpanded
            if wasPlaying {
                player?.play()
            }
        }
    }
}
