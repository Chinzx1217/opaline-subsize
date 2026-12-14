import UIKit

// MARK: - Live chat rows (Settings → Playback)
//
// The open player reads these on its next tick, so every choice shows on
// the video behind Settings at once.

extension SettingsViewController {
    var liveChatRows: [Row] {
        [.liveChatStyle, .liveChatSize, .liveChatWidth, .liveChatOpacity, .liveChatLeft]
    }

    var liveChatPickers: [Row: () -> Void] {
        [
            .liveChatStyle: pickLiveChatStyle,
            .liveChatSize: pickLiveChatSize,
            .liveChatWidth: pickLiveChatWidth,
            .liveChatOpacity: pickLiveChatOpacity
        ]
    }

    func liveChatRowInfo(_ row: Row) -> (title: String, value: String)? {
        switch row {
        case .liveChatStyle:
            return ("settings.row.liveChatStyle", LiveChatStyle.current.title)
        case .liveChatSize:
            let value = LiveChatOptions.percentTitle(LiveChatOptions.sizeScale)
            return ("settings.row.liveChatSize", value)
        case .liveChatWidth:
            let value = LiveChatOptions.percentTitle(LiveChatOptions.width)
            return ("settings.row.liveChatWidth", value)
        case .liveChatOpacity:
            let value = LiveChatOptions.opacityTitle(LiveChatOptions.opacity)
            return ("settings.row.liveChatOpacity", value)
        default:
            return nil
        }
    }

    private func pickLiveChatStyle() {
        let choices = LiveChatStyle.allCases
        showSubtitleChoices(
            "settings.row.liveChatStyle",
            titles: choices.map(\.title)
        ) { index in
            LiveChatStyle.current = choices[index]
        }
    }

    private func pickLiveChatSize() {
        let choices = LiveChatOptions.sizeChoices
        showSubtitleChoices(
            "settings.row.liveChatSize",
            titles: choices.map { LiveChatOptions.percentTitle($0) }
        ) { index in
            LiveChatOptions.sizeScale = choices[index]
        }
    }

    private func pickLiveChatWidth() {
        let choices = LiveChatOptions.widthChoices
        showSubtitleChoices(
            "settings.row.liveChatWidth",
            titles: choices.map { LiveChatOptions.percentTitle($0) }
        ) { index in
            LiveChatOptions.width = choices[index]
        }
    }

    private func pickLiveChatOpacity() {
        let choices = LiveChatOptions.opacityChoices
        showSubtitleChoices(
            "settings.row.liveChatOpacity",
            titles: choices.map { LiveChatOptions.opacityTitle($0) }
        ) { index in
            LiveChatOptions.opacity = choices[index]
        }
    }
}
