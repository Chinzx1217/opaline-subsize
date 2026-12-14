import AVFoundation
import UIKit

// MARK: - The chat and its button: live streams and their replays

extension WatchViewController {
    /// An ordinary video is only asked whether it has a chat replay once
    /// it has played this long: skipping through a list asks nothing.
    private static let replayLookupDelay: Double = 2
    /// And this long when the player has not said whether the video ever
    /// was a stream: well clear of the start.
    private static let unknownLookupDelay: Double = 10
    /// A page squeezed smaller than this (the mini player) shows no panel.
    private static let minPageHeight: CGFloat = 320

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
        guard presentedSheet != .chat else {
            // Slides away; `liveChatSheetClosed` does the rest.
            collapseSheet()
            return
        }
        liveChat.isWanted.toggle()
        applyLiveChatState(on: playerView)
        // Asked for by hand, the chat takes the place of whatever panel
        // is open; left alone it waits for that one to close.
        if liveChat.isWanted, !playerView.isFullscreen, presentedSheet != nil {
            showChatSheet()
        }
    }

    /// The chat's panel is leaving the page — dragged down, closed by its
    /// cross, or switched off on the player: all of them are the chat off.
    func liveChatSheetClosed() {
        liveChat.isWanted = false
        liveChat.stop()
        videoPlayerView?.setChatButton(visible: liveChat.hasChat, isOn: false)
    }

    /// Another video: the old stream's chat stops with its comments.
    func resetLiveChatIfStale() {
        guard liveChat.videoId != initialVideo.id else {
            return
        }
        liveChat.reset()
        chatComposer?.reset()
        if presentedSheet == .chat {
            dropSheetNow()
        }
        videoPlayerView?.setChatButton(visible: false, isOn: false)
    }

    /// Runs with every progress tick, of a stream and of a video alike.
    func updateLiveChat(on playerView: VideoPlayerView, at time: Double) {
        if playerView.extras.onChat == nil {
            playerView.extras.onChat = { [weak self] in
                self?.toggleLiveChat()
            }
            playerView.extras.onChatHold = { [weak self] in
                self?.switchChatMode()
            }
        }
        let videoId = initialVideo.id
        guard liveChat.videoId != videoId else {
            followLiveChat(on: playerView, at: time)
            return
        }
        guard isChatLookupDue(on: playerView, at: time) else {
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

    /// Where the chat is shown. In fullscreen it lies over the picture;
    /// the rest of the time it is a panel on the page — beside the video
    /// where the related list is (landscape), under it (upright) — and
    /// the picture stays clear. An open comments or queue panel keeps its
    /// place; the chat comes back when that one closes.
    func placeLiveChat(on playerView: VideoPlayerView) {
        let isOn = liveChat.hasChat && liveChat.isWanted
        let isInPicture = playerView.isFullscreen
        let flies = isOn && isInPicture && LiveChatOptions.isDanmaku
        liveChat.overlay.isActive = isOn && isInPicture && !flies
        liveChat.danmaku.isActive = flies
        liveChat.docked.isActive = isOn && !isInPicture
        if liveChat.overlay.isActive {
            liveChat.overlay.place(in: playerView)
        }
        if flies {
            liveChat.danmaku.place(in: playerView)
        }
        guard isOn, !isInPicture else {
            if presentedSheet == .chat {
                dropSheetNow()
            }
            return
        }
        liveChat.docked.refreshLook()
        let hasRoom = view.window != nil && view.bounds.height >= Self.minPageHeight
        if presentedSheet == nil, openSidePanel == nil, hasRoom {
            showChatSheet()
        }
    }

    /// The chat of this video is known: the button and the chat follow a
    /// rebuilt player and a look changed in Settings, and a replay moves
    /// on with the video.
    private func followLiveChat(on playerView: VideoPlayerView, at time: Double) {
        let isOn = liveChat.hasChat && liveChat.isWanted
        playerView.setChatButton(visible: liveChat.hasChat, isOn: isOn)
        guard liveChat.takesTick() else {
            return
        }
        placeLiveChat(on: playerView)
        guard isOn else {
            return
        }
        // Asked for only while it can be seen: not behind another panel,
        // not on a page too small to show it.
        let chat = liveChat
        // Does nothing while it runs; a chat that was stopped under a
        // video that plays on is taken up again.
        chat.start()
        chat.setShown(chat.overlay.isActive || chat.danmaku.isActive || presentedSheet == .chat)
        chat.tick(position: time)
    }

    /// The question costs a second watch page, larger than the first. A
    /// stream that is live asks at once; a video the player says once was
    /// a stream asks when it has played a little; an ordinary video never
    /// asks, so nothing extra is loaded or read while it starts and plays.
    private func isChatLookupDue(on playerView: VideoPlayerView, at time: Double) -> Bool {
        if playerView.isLiveStream {
            return true
        }
        switch LiveContentHint.isLiveContent(initialVideo.id) {
        case .some(true):
            return time >= Self.replayLookupDelay
        case .some(false):
            return false
        case .none:
            return time >= Self.unknownLookupDelay
        }
    }

    /// A long press on the chat button in fullscreen: the list over the
    /// picture, or the messages flying across it. Remembered; a chat that
    /// was off comes on in the mode chosen.
    func switchChatMode() {
        guard let playerView = videoPlayerView, playerView.isFullscreen, liveChat.hasChat else {
            return
        }
        LiveChatOptions.isDanmaku.toggle()
        liveChat.isWanted = true
        applyLiveChatState(on: playerView)
        let mode = LiveChatOptions.isDanmaku ? "danmaku" : "list"
        let key = "player.liveChat.mode." + mode
        // Clear of the seek bar and the row of buttons above it.
        let inset = (60 + 36 * playerView.extras.controlScale).rounded()
        ToastView.show(key.localized, in: playerView, bottomInset: inset)
    }

    private func applyLiveChatState(on playerView: VideoPlayerView) {
        let isOn = liveChat.isWanted
        playerView.setChatButton(visible: liveChat.hasChat, isOn: isOn)
        placeLiveChat(on: playerView)
        if isOn {
            liveChat.start()
        } else {
            liveChat.stop()
        }
    }
}
