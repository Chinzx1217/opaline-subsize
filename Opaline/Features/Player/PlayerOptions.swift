import Foundation

/// Small player switches from Settings → Playback.
enum PlayerOptions {
    static let hideRelatedKey = "player_hideRelated"
    static let padFullscreenKey = "openFullscreenOnPad"
    static let limit30Key = "player_limit30fps"
    static let swipeLevelsKey = "player_swipeLevels"
    static let dragSeekKey = "player_dragSeek"
    static let rememberSpeedKey = "player_rememberSpeed"
    static let holdSpeedChoices: [Float] = [0, 1.5, 2, 3]
    private static let holdSpeedKey = "player_holdSpeed"
    private static let lastSpeedKey = "player_lastSpeed"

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

    /// Up/down drags in fullscreen set brightness and volume.
    static var swipeLevels: Bool {
        UserDefaults.standard.bool(forKey: swipeLevelsKey)
    }

    /// A sideways drag on the picture scrubs through the video.
    static var dragSeek: Bool {
        UserDefaults.standard.bool(forKey: dragSeekKey)
    }

    /// The speed last chosen anywhere, when "remember speed" is on.
    static var rememberedSpeed: Float? {
        guard UserDefaults.standard.bool(forKey: rememberSpeedKey) else {
            return nil
        }
        return UserDefaults.standard.object(forKey: lastSpeedKey) as? Float
    }

    static func noteSpeed(_ speed: Float) {
        UserDefaults.standard.set(speed, forKey: lastSpeedKey)
    }

    static func holdSpeedTitle(_ speed: Float) -> String {
        speed > 0 ? String(format: "%g×", speed) : "player.subtitles.off".localized
    }
}

/// How the player looks once it is minimised.
enum MiniPlayerStyle: Int, CaseIterable {
    /// The card in the bottom-right corner, as before.
    case card = 0
    /// The same card with play and ±10 s buttons, dragged anywhere.
    case floating = 1
    /// One row along the bottom, as on a phone.
    case bar = 2

    private static let key = "player_miniStyle"

    static var current: MiniPlayerStyle {
        get { MiniPlayerStyle(rawValue: UserDefaults.standard.integer(forKey: key)) ?? .card }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: key) }
    }

    var title: String {
        switch self {
        case .card:
            return "settings.miniPlayer.card".localized
        case .floating:
            return "settings.miniPlayer.floating".localized
        case .bar:
            return "settings.miniPlayer.bar".localized
        }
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
        PlayerOptions.noteSpeed(speed)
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
