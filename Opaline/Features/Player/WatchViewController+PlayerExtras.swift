import AVFoundation
import UIKit

// MARK: - Chapter button, quality button, stable volume

extension WatchViewController {
    /// Runs with the player's progress ticks. Everything here only writes
    /// when a value actually changed, so it is cheap to call that often —
    /// and it survives every player rebuild without being wired into each.
    func playerTick(at time: Double) {
        guard let playerView = videoPlayerView else {
            return
        }
        dropStaleSubtitles(on: playerView)
        playerView.updateSubtitle(at: time)
        playerView.applyControlScale()
        if playerView.onQualityTapped == nil {
            playerView.onQualityTapped = { [weak self] in
                self?.showQualityPicker()
            }
            playerView.onChapterTapped = { [weak self] in
                self?.showChapterPicker()
            }
            playerView.extras.onMinimize = { [weak self] in
                self?.minimizePlayer()
            }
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
