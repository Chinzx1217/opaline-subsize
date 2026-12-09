import UIKit

// MARK: - Subtitle Handling

extension WatchViewController {
    func showSubtitlePicker() {
        var items: [PlayerMenuItem] = []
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
        items.append(contentsOf: translatedMenuItems())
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

    private func translatedMenuItems() -> [PlayerMenuItem] {
        guard let translated = translatedTrack() else {
            return []
        }
        let item = PlayerMenuItem(title: translated.name) { [weak self] in
            self?.activateSubtitle(track: translated)
        }
        return [item]
    }

    /// YouTube's machine translation of a track into the app's language,
    /// offered when the video has no track in that language itself.
    private func translatedTrack() -> SubtitleTrack? {
        let target = AppLanguage.effective.rawValue
        let hasOwn = captionTracks.contains { $0.languageCode == target }
        let source = captionTracks.first { !$0.isAsr } ?? captionTracks.first
        guard !hasOwn,
              let base = source,
              var comps = URLComponents(url: base.url, resolvingAgainstBaseURL: false)
        else {
            return nil
        }
        var query = comps.queryItems ?? []
        query.removeAll { $0.name == "tlang" }
        query.append(URLQueryItem(name: "tlang", value: target))
        comps.queryItems = query
        guard let url = comps.url else {
            return nil
        }
        return SubtitleTrack(
            name: "player.subtitles.translate".localized,
            languageCode: target,
            url: url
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
