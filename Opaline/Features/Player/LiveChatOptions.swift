import UIKit

/// How the chat over the picture is drawn (Settings → Playback → Live chat).
enum LiveChatStyle: Int, CaseIterable {
    /// As in YouTube's own apps: a dark panel, round pictures, the name in
    /// grey before the message, Super Chats as coloured cards.
    case youtube = 0
    /// The same panel without pictures and with tighter rows: more lines.
    case compact = 1
    /// No panel; every message in a rounded bubble of its own.
    case bubbles = 2
    /// No panel and no pictures: shadowed text straight on the video.
    case textOnly = 3

    private static let key = "liveChat_style"

    static var current: LiveChatStyle {
        get { LiveChatStyle(rawValue: UserDefaults.standard.integer(forKey: key)) ?? .youtube }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: key) }
    }

    var title: String {
        switch self {
        case .youtube:
            return "settings.liveChat.style.youtube".localized
        case .compact:
            return "settings.liveChat.style.compact".localized
        case .bubbles:
            return "settings.liveChat.style.bubbles".localized
        case .textOnly:
            return "settings.liveChat.style.textOnly".localized
        }
    }

    var showsAvatars: Bool {
        self == .youtube || self == .bubbles
    }

    var hasPanel: Bool {
        self == .youtube || self == .compact
    }

    /// Space between two messages, before the text size scales it.
    var rowSpacing: CGFloat {
        switch self {
        case .youtube:
            return 10
        case .compact:
            return 4
        case .bubbles:
            return 7
        case .textOnly:
            return 6
        }
    }
}

/// The live-chat settings (Settings → Playback → Live chat).
enum LiveChatOptions {
    static let onKey = "liveChat_on"
    static let replayOnKey = "liveChat_replayOn"
    static let leftKey = "liveChat_left"
    static let opacityKey = "liveChat_opacity"
    private static let sizeKey = "liveChat_textScale"
    private static let widthKey = "liveChat_width"
    /// Background of the panel: none, see-through steps, solid.
    static let opacityChoices: [Double] = [0, 0.35, 0.6, 0.8, 1]
    /// Text size against the 15 pt of YouTube's own chat.
    static let sizeChoices: [Double] = [0.85, 1, 1.15, 1.3, 1.5, 1.75]
    /// Share of the picture's width the chat takes.
    static let widthChoices: [Double] = [0.28, 0.36, 0.44, 0.52]
    private static let baseFontSize: CGFloat = 15

    /// The chat of a stream that is live.
    static var isOn: Bool {
        get { UserDefaults.standard.bool(forKey: onKey) }
        set { UserDefaults.standard.set(newValue, forKey: onKey) }
    }

    /// The chat replay of a finished stream: a choice of its own.
    static var isReplayOn: Bool {
        get { UserDefaults.standard.bool(forKey: replayOnKey) }
        set { UserDefaults.standard.set(newValue, forKey: replayOnKey) }
    }

    /// YouTube refused a chat message from this sign-in in the way that
    /// says the sign-in itself cannot write in a chat; the box then says
    /// so instead of failing again. A long press on the box asks anew.
    static var isSendRefused: Bool {
        get { UserDefaults.standard.bool(forKey: "liveChat_sendRefused") }
        set { UserDefaults.standard.set(newValue, forKey: "liveChat_sendRefused") }
    }

    /// In fullscreen: the messages fly across the picture (弹幕) instead
    /// of standing in a list. Switched by a long press on the chat button.
    static var isDanmaku: Bool {
        get { UserDefaults.standard.bool(forKey: "liveChat_danmaku") }
        set { UserDefaults.standard.set(newValue, forKey: "liveChat_danmaku") }
    }

    static var isLeft: Bool {
        UserDefaults.standard.bool(forKey: leftKey)
    }

    static var opacity: Double {
        get { UserDefaults.standard.object(forKey: opacityKey) as? Double ?? 0.6 }
        set { UserDefaults.standard.set(newValue, forKey: opacityKey) }
    }

    /// An iPad is watched from further away, so it starts two sizes up.
    static var sizeScale: Double {
        get {
            let stored = UserDefaults.standard.double(forKey: sizeKey)
            if stored > 0 {
                return stored
            }
            return UIDevice.current.userInterfaceIdiom == .pad ? 1.3 : 1
        }
        set { UserDefaults.standard.set(newValue, forKey: sizeKey) }
    }

    static var width: Double {
        get {
            let stored = UserDefaults.standard.double(forKey: widthKey)
            return stored > 0 ? stored : 0.36
        }
        set { UserDefaults.standard.set(newValue, forKey: widthKey) }
    }

    static var fontSize: CGFloat {
        (baseFontSize * CGFloat(sizeScale)).rounded()
    }

    /// Everything the look depends on in one value: the overlay redraws
    /// itself when this changes, so Settings apply to the open video.
    static var signature: String {
        "\(LiveChatStyle.current.rawValue) \(sizeScale) \(width) \(opacity) \(isLeft)"
    }

    static func percentTitle(_ value: Double) -> String {
        "\(Int((value * 100).rounded()))%"
    }

    static func opacityTitle(_ value: Double) -> String {
        switch value {
        case 0:
            return "settings.liveChat.transparent".localized
        case 1:
            return "settings.liveChat.opaque".localized
        default:
            return percentTitle(value)
        }
    }
}
