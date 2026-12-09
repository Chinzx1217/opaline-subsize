import AVFoundation
import UIKit

// MARK: - PlaybackContext

extension ShortsPlayerView: PlaybackContext {
    func attachPrepared(_ prepared: PreparedPlayback, resumeAt: CMTime?) {
        play(entry: Entry(
            videoId: facade.currentVideoId ?? "",
            item: prepared.item,
            source: facade.activeVideoSource,
            loader: prepared.resourceLoader
        ))
    }

    func updateStatusLabel(_ text: String) {
        statusLabel.text = text
    }

    func showPlaybackError(_ message: String) {
        statusLabel.text = message
        // Nothing will draw, so stop waiting for a frame — the message lives
        // in this view and would stay invisible behind the hidden alpha.
        awaitedItem = nil
        alpha = 1
    }

    func startObservingPlayerItem(_ item: AVPlayerItem) {}

    func stopObservingPlayerItem(_ item: AVPlayerItem) {}

    func setCaptionTracks(_ tracks: [SubtitleTrack]) {}
}

// MARK: - Hold for 2x

extension ShortsPlayerView {
    /// Double speed while a finger is held on the short.
    func setBoosted(_ boosted: Bool) {
        let boost = PlayerOptions.holdSpeed
        guard player.rate > 0, boost > 0 else {
            return
        }
        player.rate = boosted ? boost : 1
    }
}
