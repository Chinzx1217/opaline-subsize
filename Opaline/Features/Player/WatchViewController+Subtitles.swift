import UIKit

/// The caption choice, carried from one video to the next: the language
/// last turned on, or nothing once captions were turned off.
enum SubtitleMemory {
    private static let key = "subtitle_lastLanguage"

    static var language: String? {
        get { UserDefaults.standard.string(forKey: key) }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }
}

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
        let target = CommentTranslator.language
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

    /// `remember` is false when the app, not the user, picked the track.
    func activateSubtitle(track: SubtitleTrack, remember: Bool = true) {
        if remember {
            SubtitleMemory.language = track.languageCode
        }
        activeSubtitleLanguage = track.languageCode
        videoPlayerView?.setCaptionTracks(
            captionTracks,
            activeLanguage: track.languageCode
        )
        // The lines belong to the video they were asked for: a slow answer
        // must not land on whatever is playing by the time it arrives.
        let videoId = initialVideo.id
        SubtitleService.shared.load(track: track) { [weak self] cues in
            DispatchQueue.main.async {
                guard let self,
                      self.initialVideo.id == videoId,
                      self.activeSubtitleLanguage == track.languageCode
                else {
                    return
                }
                self.videoPlayerView?.extras.subtitleVideoId = videoId
                self.videoPlayerView?.setSubtitleCues(cues)
            }
        }
    }

    func deactivateSubtitles() {
        SubtitleMemory.language = nil
        activeSubtitleLanguage = nil
        videoPlayerView?.clearSubtitles()
        videoPlayerView?.setCaptionTracks(
            captionTracks,
            activeLanguage: nil
        )
    }

    /// A new list of tracks landed: drop the old lines and, if captions
    /// were left on, turn them on again for this video — in the language
    /// used last, else translated into it, else whatever the video has.
    func restoreSubtitles() {
        videoPlayerView?.clearSubtitles()
        activeSubtitleLanguage = nil
        guard let wanted = SubtitleMemory.language, !captionTracks.isEmpty else {
            return
        }
        let own = captionTracks.first { $0.languageCode == wanted }
        let translated = wanted == CommentTranslator.language ? translatedTrack() : nil
        let other = captionTracks.first { !$0.isAsr } ?? captionTracks.first
        guard let track = own ?? translated ?? other else {
            return
        }
        activateSubtitle(track: track, remember: false)
    }

    /// Lines still on screen from the video before this one are removed
    /// as soon as the new one plays, whether or not it has captions.
    func dropStaleSubtitles(on playerView: VideoPlayerView) {
        guard !playerView.subtitleCues.isEmpty,
              playerView.extras.subtitleVideoId != initialVideo.id
        else {
            return
        }
        playerView.clearSubtitles()
        activeSubtitleLanguage = nil
    }
}
