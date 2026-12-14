import AVFoundation
import UIKit

// MARK: - Chapter button, quality button, stable volume

extension WatchViewController {
    /// Runs with the player's progress ticks, ten times a second. Only the
    /// subtitles and the chat need looking at that often; the rest waits
    /// for `slowTick`.
    func playerTick(at time: Double) {
        guard let playerView = videoPlayerView else {
            return
        }
        dropStaleSubtitles(on: playerView)
        playerView.updateSubtitle(at: time)
        if isSlowTickDue(on: playerView) {
            slowTick(on: playerView, at: time)
        }
        updateLiveChat(on: playerView, at: time)
    }

    /// Once a second, and at once for another video, a rebuilt player
    /// (whose volume starts at full again) and into or out of fullscreen
    /// (whose title and arrow must not come late).
    private func isSlowTickDue(on playerView: VideoPlayerView) -> Bool {
        let extras = playerView.extras
        var hasher = Hasher()
        hasher.combine(initialVideo.id)
        hasher.combine(playerView.player.map { ObjectIdentifier($0) })
        hasher.combine(playerView.isFullscreen)
        let key = hasher.finalize()
        let now = Date()
        guard extras.slowTickKey != key || now.timeIntervalSince(extras.lastSlowTick) >= 1 else {
            return false
        }
        extras.slowTickKey = key
        extras.lastSlowTick = now
        return true
    }

    /// Everything here only writes when a value actually changed, and it
    /// survives every player rebuild without being wired into each.
    private func slowTick(on playerView: VideoPlayerView, at time: Double) {
        playerView.applyControlScale()
        if playerView.onQualityTapped == nil {
            playerView.onQualityTapped = { [weak self] in
                self?.showQualityPicker()
            }
            playerView.onChapterTapped = { [weak self] in
                self?.showChapterPicker()
            }
            wireFullscreenExtras(playerView)
        }
        if playerView.extras.chapterMarks != pageChapters {
            playerView.setChapters(pageChapters)
        }
        playerView.updateChapterTitle(at: time)
        playerView.setOverlayTitle(initialVideo.title)
        let source = playbackFacade.activeVideoSource
        playerView.setQualityTitle(source?.currentQuality?.label)
        let volume = VolumeBalance.volume(for: initialVideo.id)
        if let player = playerView.player, player.volume != volume {
            player.volume = volume
        }
    }

    /// Down to the mini player, as dragging the page down does.
    func minimizePlayer() {
        var current: UIViewController? = self
        while let controller = current {
            if let panel = controller as? PlayerPanelViewController {
                panel.collapse(animated: true)
                return
            }
            current = controller.parent
        }
    }

    /// YouTube's own chapters, or the description's timestamp lines.
    func applyChapters(from page: WatchPage) {
        pageChapters = page.chapters.count >= 2
            ? page.chapters
            : Self.descriptionChapters(descriptionText)
        videoPlayerView?.setChapters(pageChapters)
    }
}
