import UIKit

// MARK: - Sleep timer

extension WatchViewController {
    /// The row for the player's settings menu; shows the minutes left.
    func sleepTimerMenuItem() -> PlayerMenuItem {
        var title = "player.menu.sleepTimer".localized
        if let left = SleepTimer.shared.minutesLeft {
            title += " (\(left) min)"
        }
        return PlayerMenuItem(title: title) { [weak self] in
            self?.showSleepTimerPicker()
        }
    }

    /// The speed last used on this channel, when the setting is on.
    func applyChannelSpeed(from page: WatchPage) {
        let channelId = page.channelInfo?.id ?? page.video.channelId
        ChannelSpeedStore.currentChannelId = channelId
        let own = channelId.flatMap { ChannelSpeedStore.speed(for: $0) }
        guard let speed = own ?? PlayerOptions.rememberedSpeed,
              let playerView = videoPlayerView,
              playerView.playbackSpeed != speed
        else {
            return
        }
        playerView.speedSlider.value = speed
        playerView.speedLabel.text = playerView.formatSpeedLabel(speed)
        playerView.playbackSpeed = speed
    }

    private func showSleepTimerPicker() {
        var items = SleepTimer.minuteChoices.map { minutes -> PlayerMenuItem in
            PlayerMenuItem(title: "\(minutes) min") { [weak self] in
                SleepTimer.shared.start(minutes: minutes) {
                    self?.videoPlayerView?.player?.pause()
                }
            }
        }
        if SleepTimer.shared.minutesLeft != nil {
            let off = PlayerMenuItem(
                title: "player.subtitles.off".localized,
                isDestructive: true
            ) {
                SleepTimer.shared.cancel()
            }
            items.insert(off, at: 0)
        }
        presentPlayerMenu(
            title: "player.menu.sleepTimer".localized, items: items
        )
    }
}
