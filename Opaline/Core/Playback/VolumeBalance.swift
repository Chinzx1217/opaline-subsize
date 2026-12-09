import Foundation

/// "Stable volume": YouTube reports how much louder than its reference
/// level each video is, and its own players turn loud videos down by that
/// much. Quiet videos are left alone, as there.
enum VolumeBalance {
    static let enabledKey = "player_volumeBalance"
    private static var loudness: [String: Double] = [:]
    private static let lock = NSLock()

    /// Reads the loudness out of a /player response.
    static func note(_ json: [String: Any]) {
        let details = json["videoDetails"] as? [String: Any]
        let config = (json["playerConfig"] as? [String: Any])?["audioConfig"]
            as? [String: Any]
        guard let videoId = details?["videoId"] as? String,
              let level = config?["loudnessDb"] as? Double
        else {
            return
        }
        lock.lock()
        if loudness.count > 60 {
            loudness.removeAll()
        }
        loudness[videoId] = level
        lock.unlock()
    }

    /// The player volume for this video: 1 unless the setting is on and
    /// the video is louder than the reference.
    static func volume(for videoId: String) -> Float {
        guard UserDefaults.standard.bool(forKey: enabledKey) else {
            return 1
        }
        lock.lock()
        let level = loudness[videoId]
        lock.unlock()
        guard let level, level > 0 else {
            return 1
        }
        return Float(pow(10, -level / 20))
    }
}
