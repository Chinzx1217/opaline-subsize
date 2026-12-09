import AVFoundation
import UIKit

// MARK: - Out of the way while Shorts are on screen

extension MiniPlayerBar {
    /// The mini player on screen, if there is one.
    static weak var current: MiniPlayerBar?
    private static var isSuspended = false
    private static var wasPlaying = false

    /// Shorts take the whole screen and the sound: the mini player is
    /// hidden and paused while they show, and comes back — playing again
    /// if it was — once they are left.
    static func setSuspended(_ suspended: Bool) {
        guard let bar = current else {
            isSuspended = false
            return
        }
        if suspended {
            guard !bar.isHidden, !isSuspended else {
                return
            }
            isSuspended = true
            wasPlaying = (bar.player?.rate ?? 0) != 0
            bar.player?.pause()
            bar.isHidden = true
        } else if isSuspended {
            isSuspended = false
            bar.isHidden = false
            if wasPlaying {
                bar.player?.play()
            }
        }
    }
}
