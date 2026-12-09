import Foundation

/// Small player switches from Settings → Playback.
enum PlayerOptions {
    static let hideRelatedKey = "player_hideRelated"
    static let padFullscreenKey = "openFullscreenOnPad"
    static let limit30Key = "player_limit30fps"

    static var hidesRelated: Bool {
        UserDefaults.standard.bool(forKey: hideRelatedKey)
    }

    static var limits30fps: Bool {
        UserDefaults.standard.bool(forKey: limit30Key)
    }
}

/// The playback speed last chosen on each channel (when the setting is on).
enum ChannelSpeedStore {
    static let enabledKey = "player_rememberChannelSpeed"
    private static let storeKey = "player_channelSpeeds"

    /// The channel of the video on screen: where a new speed is kept.
    static var currentChannelId: String?

    static func speed(for channelId: String) -> Float? {
        guard UserDefaults.standard.bool(forKey: enabledKey) else {
            return nil
        }
        let all = UserDefaults.standard.dictionary(forKey: storeKey)
        return (all?[channelId] as? Double).map { Float($0) }
    }

    static func remember(_ speed: Float) {
        guard UserDefaults.standard.bool(forKey: enabledKey),
              let channelId = currentChannelId
        else {
            return
        }
        var all = UserDefaults.standard.dictionary(forKey: storeKey) ?? [:]
        all[channelId] = Double(speed)
        UserDefaults.standard.set(all, forKey: storeKey)
    }
}
