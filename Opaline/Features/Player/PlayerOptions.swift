import Foundation

/// Small player switches from Settings → Playback.
enum PlayerOptions {
    static let hideRelatedKey = "player_hideRelated"
    static let padFullscreenKey = "openFullscreenOnPad"

    static var hidesRelated: Bool {
        UserDefaults.standard.bool(forKey: hideRelatedKey)
    }
}
