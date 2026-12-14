import Foundation

/// Whether a video is, or once was, a live stream, as its /player response
/// says. Only those have a chat, so an ordinary video is never asked about
/// one: that question is a second watch page, larger than the first, and
/// reading it competes with the video for a small processor.
enum LiveContentHint {
    enum Kind {
        /// The player has not said.
        case unknown
        case ordinary
        case stream
    }

    private static var known: [String: Bool] = [:]
    private static let lock = NSLock()

    /// Reads the flag out of a /player response.
    static func note(_ json: [String: Any]) {
        guard let details = json["videoDetails"] as? [String: Any],
              let videoId = details["videoId"] as? String,
              let isLive = details["isLiveContent"] as? Bool
        else {
            return
        }
        lock.lock()
        if known.count > 60 {
            known.removeAll()
        }
        known[videoId] = isLive
        lock.unlock()
    }

    static func kind(of videoId: String) -> Kind {
        lock.lock()
        let isLive = known[videoId]
        lock.unlock()
        guard let isLive else {
            return .unknown
        }
        return isLive ? .stream : .ordinary
    }
}
