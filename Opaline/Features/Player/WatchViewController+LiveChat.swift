import AVFoundation
import UIKit

// MARK: - Live streams: the chat overlay and its button

extension WatchViewController {
    /// Progress ticks of a live stream. Its items have no duration, so the
    /// normal tick never runs for them; this one does the same upkeep and
    /// looks after the chat.
    func liveTick() {
        guard let playerView = videoPlayerView else {
            return
        }
        playerTick(at: playerView.player?.currentTime().seconds ?? 0)
        updateLiveChat(on: playerView)
    }

    /// The button the player shows for the chat: on or off, remembered.
    func toggleLiveChat() {
        guard let playerView = videoPlayerView, liveChat.hasChat else {
            return
        }
        LiveChatOptions.isOn.toggle()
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

    private func updateLiveChat(on playerView: VideoPlayerView) {
        if playerView.extras.onChat == nil {
            playerView.extras.onChat = { [weak self] in
                self?.toggleLiveChat()
            }
        }
        let videoId = initialVideo.id
        guard liveChat.videoId != videoId else {
            // Follows a rebuilt player, and a side or look changed in
            // Settings, on the next tick.
            if liveChat.hasChat, LiveChatOptions.isOn {
                liveChat.overlay.place(in: playerView)
            }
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

    private func applyLiveChatState(on playerView: VideoPlayerView) {
        let isOn = LiveChatOptions.isOn
        playerView.setChatButton(visible: liveChat.hasChat, isOn: isOn)
        liveChat.overlay.place(in: playerView)
        if isOn {
            liveChat.start()
        } else {
            liveChat.stop()
        }
    }
}
