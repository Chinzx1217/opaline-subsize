import AVFoundation
import UIKit

/// A chapter of the video: YouTube's own list, or the description's
/// timestamp lines when the video has none.
struct VideoChapter: Equatable {
    let start: Double
    let title: String
    var thumbnailURL: String?
}

// MARK: - Chapters

extension WatchViewController {
    var chapters: [VideoChapter] {
        pageChapters
    }

    /// The description's lines that open with a timestamp ("1:23 Title").
    static func descriptionChapters(_ text: String) -> [VideoChapter] {
        let found = text
            .components(separatedBy: .newlines)
            .compactMap { chapter(in: $0) }
        return found.count >= 2 ? found : []
    }

    private static func chapter(in line: String) -> VideoChapter? {
        let text = line.trimmingCharacters(in: .whitespaces)
        let pattern = #"^[\(\[]?(\d{1,2}:)?\d{1,2}:\d{2}[\)\]]?"#
        guard let range = text.range(of: pattern, options: .regularExpression) else {
            return nil
        }
        let stamp = text[range].trimmingCharacters(
            in: CharacterSet(charactersIn: "()[]")
        )
        let start = stamp.split(separator: ":")
            .compactMap { Double($0) }
            .reduce(0) { $0 * 60 + $1 }
        let title = text[range.upperBound...].trimmingCharacters(
            in: CharacterSet(charactersIn: " -–—:|\t")
        )
        guard !title.isEmpty else {
            return nil
        }
        return VideoChapter(start: start, title: title)
    }

    /// The row for the player's settings menu, when the video has chapters.
    func chapterMenuItems() -> [PlayerMenuItem] {
        guard !chapters.isEmpty else {
            return []
        }
        let title = "player.menu.chapters".localized
        let item = PlayerMenuItem(title: title) { [weak self] in
            self?.showChapterPicker()
        }
        return [item]
    }

    /// The list slides in over the right side of the picture; the video
    /// keeps its size underneath.
    func showChapterPicker() {
        guard let playerView = videoPlayerView, !chapters.isEmpty else {
            return
        }
        let time = playerView.player.map { CMTimeGetSeconds($0.currentTime()) } ?? 0
        ChapterPanelView.show(in: playerView, chapters: chapters, time: time) { [weak self] in
            self?.seekPlayer(to: $0)
        }
    }

    func seekPlayer(to seconds: Double) {
        videoPlayerView?.player?.seek(
            to: CMTime(seconds: seconds, preferredTimescale: 1_000),
            toleranceBefore: .zero,
            toleranceAfter: .zero
        )
    }
}
