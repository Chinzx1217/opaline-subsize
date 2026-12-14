import AVFoundation
import UIKit

// MARK: - The chat overlay and its button: live streams and their replays

extension WatchViewController {
    /// An ordinary video is only asked whether it has a chat replay once
    /// it has played this long: skipping through a list asks nothing.
    private static let replayLookupDelay: Double = 2

    /// Progress ticks of a live stream. Its items have no duration, so the
    /// normal tick never runs for them; this one does the same upkeep.
    func liveTick() {
        guard let playerView = videoPlayerView else {
            return
        }
        playerTick(at: playerView.player?.currentTime().seconds ?? 0)
    }

    /// The button the player shows for the chat: on or off, remembered —
    /// one choice for live chats, another for replays.
    func toggleLiveChat() {
        guard let playerView = videoPlayerView, liveChat.hasChat else {
            return
        }
        liveChat.isWanted.toggle()
        applyLiveChatState(on: playerView)
    }

    /// Another video: the old stream's chat stops with its comments.
    func resetLiveChatIfStale() {
        guard liveChat.videoId != initialVideo.id else {
            return
        }
        liveChat.reset()
        videoPlayerView?.setChatButton(visible: false, isOn: false)
    }

    /// Runs with every progress tick, of a stream and of a video alike.
    func updateLiveChat(on playerView: VideoPlayerView, at time: Double) {
        if playerView.extras.onChat == nil {
            playerView.extras.onChat = { [weak self] in
                self?.toggleLiveChat()
            }
        }
        let videoId = initialVideo.id
        guard liveChat.videoId != videoId else {
            followLiveChat(on: playerView, at: time)
            return
        }
        guard playerView.isLiveStream || time >= Self.replayLookupDelay else {
            return
        }
        playerView.setChatButton(visible: false, isOn: false)
        liveChat.prepare(videoId: videoId) { [weak self] found in
            guard found, let self, let current = self.videoPlayerView else {
                return
            }
            self.applyLiveChatState(on: current)
        }
    }

    /// The chat of this video is known: the button and the overlay follow
    /// a rebuilt player and a look changed in Settings, and a replay moves
    /// on with the video.
    private func followLiveChat(on playerView: VideoPlayerView, at time: Double) {
        let isOn = liveChat.hasChat && liveChat.isWanted
        playerView.setChatButton(visible: liveChat.hasChat, isOn: isOn)
        guard isOn, liveChat.takesTick() else {
            return
        }
        liveChat.overlay.place(in: playerView)
        liveChat.tick(position: time)
    }

    private func applyLiveChatState(on playerView: VideoPlayerView) {
        let isOn = liveChat.isWanted
        playerView.setChatButton(visible: liveChat.hasChat, isOn: isOn)
        liveChat.overlay.place(in: playerView)
        if isOn {
            liveChat.start()
        } else {
            liveChat.stop()
        }
    }
}
