import Foundation

/// Which player a short opens in when tapped from a feed.
///
/// Temporary (issue #34): the vertical viewer still lacks a seek bar,
/// captions and the overflow menu, so the regular player stays available
/// as an escape hatch until it catches up.
enum ShortsPlayerMode: String, CaseIterable {
    case vertical = "vertical_viewer"
    case regular = "watch_player"

    static var selected: ShortsPlayerMode {
        get {
            let raw = UserDefaults.standard.string(
                forKey: UserDefaultsKeys.Feed.shortsPlayer
            )
            return raw.flatMap(ShortsPlayerMode.init) ?? .vertical
        }
        set {
            UserDefaults.standard.set(
                newValue.rawValue,
                forKey: UserDefaultsKeys.Feed.shortsPlayer
            )
        }
    }

    var displayName: String {
        switch self {
        case .vertical:
            return "settings.shortsPlayer.vertical".localized
        case .regular:
            return "settings.shortsPlayer.regular".localized
        }
    }
}

/// The quality Shorts play at: the videos' own setting, or a choice of
/// their own that applies while the vertical viewer is on screen.
enum ShortsQuality {
    static let options = ["same", "1080p", "720p", "480p", "360p"]
    private static let key = "shortsQuality"

    /// Set by the Shorts viewer while it is on screen.
    static var isViewerActive = false

    static var selected: String {
        get { UserDefaults.standard.string(forKey: key) ?? "same" }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }

    /// The Shorts' own quality, when one is set and Shorts are showing.
    static var activeChoice: String? {
        isViewerActive && selected != "same" ? selected : nil
    }

    static func displayName(_ option: String) -> String {
        option == "same" ? "settings.shortsQuality.same".localized : option
    }
}

/// On: each fetched page's shorts collapse into their own shelf in the
/// subscriptions feed. Off: they stay inline as ordinary videos.
enum ShortsGrouping {
    static var isEnabled: Bool {
        get {
            UserDefaults.standard.object(
                forKey: UserDefaultsKeys.Feed.groupShorts
            ) as? Bool ?? true
        }
        set {
            UserDefaults.standard.set(
                newValue, forKey: UserDefaultsKeys.Feed.groupShorts
            )
            NotificationCenter.default.post(
                name: .shortsGroupingSettingDidChange, object: nil
            )
        }
    }
}

extension Notification.Name {
    static let shortsGroupingSettingDidChange = Notification.Name(
        "shortsGroupingSettingDidChange"
    )
}
