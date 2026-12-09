import Foundation

// MARK: - Chapters

extension InnertubeClient {
    /// YouTube's own chapter list, wherever the watch response carries it:
    /// the player bar's markers (`chapterRenderer`) or the chapters panel
    /// (`macroMarkersListItemRenderer`). Empty when the video has none.
    static func parseChapters(_ json: [String: Any]) -> [VideoChapter] {
        var bar: [VideoChapter] = []
        var list: [VideoChapter] = []
        // Where chapters live; the whole response only when they are not there.
        for key in ["playerOverlays", "engagementPanels"] {
            if let part = json[key] {
                collectChapters(in: part, bar: &bar, list: &list, depth: 0)
            }
        }
        if bar.count < 2, list.count < 2 {
            (bar, list) = ([], [])
            collectChapters(in: json, bar: &bar, list: &list, depth: 0)
        }
        let found = bar.count >= 2 ? bar : list
        var seen = Set<Int>()
        let unique = found
            .sorted { $0.start < $1.start }
            .filter { seen.insert(Int($0.start)).inserted }
        return unique.count >= 2 ? unique : []
    }

    private static func collectChapters(
        in value: Any,
        bar: inout [VideoChapter],
        list: inout [VideoChapter],
        depth: Int
    ) {
        guard depth < 60 else {
            return
        }
        if let dict = value as? [String: Any] {
            if let chapter = barChapter(dict["chapterRenderer"]) {
                bar.append(chapter)
            } else if let chapter = listChapter(dict["macroMarkersListItemRenderer"]) {
                list.append(chapter)
            } else {
                for child in dict.values {
                    collectChapters(in: child, bar: &bar, list: &list, depth: depth + 1)
                }
            }
        } else if let array = value as? [Any] {
            for child in array {
                collectChapters(in: child, bar: &bar, list: &list, depth: depth + 1)
            }
        }
    }

    private static func number(_ value: Any?) -> Double? {
        if let text = value as? String {
            return Double(text)
        }
        return value as? Double
    }

    private static func barChapter(_ value: Any?) -> VideoChapter? {
        guard let renderer = value as? [String: Any],
              let title = simpleText(from: renderer["title"]),
              let millis = number(renderer["timeRangeStartMillis"])
        else {
            return nil
        }
        let picture = extractThumbnailURL(from: renderer["thumbnail"])
        return VideoChapter(start: millis / 1_000, title: title, thumbnailURL: picture)
    }

    private static func listChapter(_ value: Any?) -> VideoChapter? {
        guard let renderer = value as? [String: Any],
              let title = simpleText(from: renderer["title"])
        else {
            return nil
        }
        let endpoint = (renderer["onTap"] as? [String: Any])?["watchEndpoint"]
            as? [String: Any]
        let picture = extractThumbnailURL(from: renderer["thumbnail"])
        if let start = number(endpoint?["startTimeSeconds"]) {
            return VideoChapter(start: start, title: title, thumbnailURL: picture)
        }
        guard let stamp = simpleText(from: renderer["timeDescription"]) else {
            return nil
        }
        let parts = stamp.split(separator: ":").map { Double($0) }
        guard !parts.isEmpty, !parts.contains(nil) else {
            return nil
        }
        let start = parts.compactMap { $0 }.reduce(0) { $0 * 60 + $1 }
        return VideoChapter(start: start, title: title, thumbnailURL: picture)
    }
}

extension WatchPage {
    /// The same page with the chapters its response carried.
    func withChapters(from json: [String: Any]) -> WatchPage {
        var page = self
        page.chapters = InnertubeClient.parseChapters(json)
        return page
    }
}
