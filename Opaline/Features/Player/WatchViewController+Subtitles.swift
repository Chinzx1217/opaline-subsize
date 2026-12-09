import UIKit

// MARK: - Subtitle Handling

extension WatchViewController {
    func showSubtitlePicker() {
        // First: a long language list scrolls, and a last row would hide.
        var items: [PlayerMenuItem] = [subtitleSizeMenuItem()]
        if activeSubtitleLanguage != nil {
            items.append(
                PlayerMenuItem(
                    title: "player.subtitles.off".localized,
                    isDestructive: true
                ) { [weak self] in
                    self?.deactivateSubtitles()
                }
            )
        }
        for track in captionTracks {
            let suffix = track.isAsr
                ? "player.subtitles.autoSuffix".localized : ""
            items.append(
                PlayerMenuItem(title: track.name + suffix) { [weak self] in
                    self?.activateSubtitle(track: track)
                }
            )
        }
        presentPlayerMenu(
            title: "player.menu.subtitles".localized, items: items
        )
    }

    /// Opens the size choices once the subtitle menu has gone.
    private func subtitleSizeMenuItem() -> PlayerMenuItem {
        PlayerMenuItem(
            title: "player.subtitles.size".localized
        ) { [weak self] in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                self?.showSubtitleSizePicker()
            }
        }
    }

    private func showSubtitleSizePicker() {
        let current = SubtitleSize.stored
        let items = SubtitleSize.choices.map { choice -> PlayerMenuItem in
            let mark = choice == current ? "✓ " : ""
            let title = mark + SubtitleSize.title(choice)
            return PlayerMenuItem(title: title) { [weak self] in
                SubtitleSize.stored = choice
                self?.videoPlayerView?.applySubtitleSize()
            }
        }
        presentPlayerMenu(
            title: "player.subtitles.size".localized, items: items
        )
    }

    func activateSubtitle(track: SubtitleTrack) {
        activeSubtitleLanguage = track.languageCode
        videoPlayerView?.setCaptionTracks(
            captionTracks,
            activeLanguage: track.languageCode
        )
        SubtitleService.shared.load(
            track: track
        ) { [weak self] cues in
            self?.videoPlayerView?.setSubtitleCues(cues)
        }
    }

    func deactivateSubtitles() {
        activeSubtitleLanguage = nil
        videoPlayerView?.clearSubtitles()
        videoPlayerView?.setCaptionTracks(
            captionTracks,
            activeLanguage: nil
        )
    }
}
