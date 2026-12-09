import Foundation

/// Small player switches from Settings → Playback.
enum PlayerOptions {
    static let hideRelatedKey = "player_hideRelated"
    static let padFullscreenKey = "openFullscreenOnPad"
    static let limit30Key = "player_limit30fps"
    static let holdSpeedChoices: [Float] = [0, 1.5, 2, 3]
    private static let holdSpeedKey = "player_holdSpeed"

    static var hidesRelated: Bool {
        UserDefaults.standard.bool(forKey: hideRelatedKey)
    }

    /// The speed while a finger is held on the picture; 0 turns it off.
    static var holdSpeed: Float {
        get { UserDefaults.standard.object(forKey: holdSpeedKey) as? Float ?? 2 }
        set { UserDefaults.standard.set(newValue, forKey: holdSpeedKey) }
    }

    static var limits30fps: Bool {
        UserDefaults.standard.bool(forKey: limit30Key)
    }
}

extension PlayerOptions {
    static func holdSpeedTitle(_ speed: Float) -> String {
        speed > 0 ? String(format: "%g×", speed) : "player.subtitles.off".localized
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
