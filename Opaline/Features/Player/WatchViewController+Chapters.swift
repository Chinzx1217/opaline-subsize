import AVFoundation
import UIKit

/// A chapter read from the description's timestamp list.
struct VideoChapter {
    let start: Double
    let title: String
}

// MARK: - Chapters

extension WatchViewController {
    /// The description's lines that open with a timestamp ("1:23 Title"),
    /// which is where YouTube's own chapters come from.
    var chapters: [VideoChapter] {
        let found = descriptionText
            .components(separatedBy: .newlines)
            .compactMap { Self.chapter(in: $0) }
        guard found.count >= 2 else {
            return []
        }
        return found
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

    private static func clock(_ seconds: Double) -> String {
        let total = Int(seconds)
        let hours = total / 60 / 60
        let minutes = total / 60 % 60
        let secs = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%d:%02d", minutes, secs)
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

    func showChapterPicker() {
        let items = chapters.map { chapter -> PlayerMenuItem in
            let title = Self.clock(chapter.start) + "  " + chapter.title
            return PlayerMenuItem(title: title) { [weak self] in
                self?.seekToChapter(chapter)
            }
        }
        presentPlayerMenu(
            title: "player.menu.chapters".localized, items: items
        )
    }

    private func seekToChapter(_ chapter: VideoChapter) {
        videoPlayerView?.player?.seek(
            to: CMTime(seconds: chapter.start, preferredTimescale: 1_000),
            toleranceBefore: .zero,
            toleranceAfter: .zero
        )
    }
}
