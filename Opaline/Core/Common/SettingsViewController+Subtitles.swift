import UIKit

// MARK: - Subtitle style and player option rows

extension SettingsViewController {
    private static let toggleOptions: [Row: (key: String, title: String)] = [
        .padFullscreen: (PlayerOptions.padFullscreenKey, "settings.row.padFullscreen"),
        .hideRelated: (PlayerOptions.hideRelatedKey, "settings.row.hideRelated"),
        .channelSpeed: (ChannelSpeedStore.enabledKey, "settings.row.channelSpeed"),
        .limit30fps: (PlayerOptions.limit30Key, "settings.row.limit30fps"),
        .swipeLevels: (PlayerOptions.swipeLevelsKey, "settings.row.swipeLevels"),
        .dragSeek: (PlayerOptions.dragSeekKey, "settings.row.dragSeek"),
        .volumeBalance: (VolumeBalance.enabledKey, "settings.row.volumeBalance"),
        .rememberSpeed: (PlayerOptions.rememberSpeedKey, "settings.row.rememberSpeed"),
        .commentsLeft: (PanelSide.commentsLeftKey, "settings.row.commentsLeft"),
        .chaptersLeft: (PanelSide.chaptersLeftKey, "settings.row.chaptersLeft"),
        .liveChatLeft: (LiveChatOptions.leftKey, "settings.row.liveChatLeft")
    ]

    /// The style page first, then the switch that hands the look over to
    /// the system's caption style instead.
    var subtitleRows: [Row] {
        [.pageSubtitleStyle, .subtitleFollowSystem]
    }

    /// The app's own subtitle look, used while the system style is not
    /// followed.
    var subtitleStyleRows: [Row] {
        [
            .subtitleSize, .subtitleFont, .subtitleBold,
            .subtitleColor, .subtitleBackground, .subtitleEdge
        ]
    }

    private var optionPickers: [Row: () -> Void] {
        [
            .subtitleSize: pickSubtitleSize,
            .subtitleFont: pickSubtitleFont,
            .subtitleColor: pickSubtitleColor,
            .subtitleBackground: pickSubtitleBackground,
            .subtitleEdge: pickSubtitleEdge,
            .translateLanguage: pickTranslateLanguage,
            .holdSpeed: pickHoldSpeed,
            .miniPlayerStyle: pickMiniPlayerStyle,
            .shortsQuality: pickShortsQuality,
            .controlScale: pickControlScale,
            .liveChatOpacity: pickLiveChatOpacity
        ]
    }

    private static func languageName(_ code: String) -> String {
        Locale(identifier: AppLanguage.effective.rawValue)
            .localizedString(forIdentifier: code) ?? code
    }

    /// The language comments and auto-translated subtitles are put into.
    func makeTranslateLanguageCell() -> UITableViewCell {
        makeDisclosureCell(
            "settings.row.translateLanguage".localized,
            value: Self.languageName(CommentTranslator.language)
        )
    }

    /// Rows that show their current choice and open a picker.
    func makeOptionValueCell(_ row: Row) -> UITableViewCell {
        row == .translateLanguage ? makeTranslateLanguageCell() : makeSubtitleCell(row)
    }

    func makeSubtitleCell(_ row: Row) -> UITableViewCell {
        if let info = subtitleRowInfo(row) {
            return makeDisclosureCell(info.title.localized, value: info.value)
        }
        if row == .subtitleBold {
            return makeToggleCell(
                "settings.row.subtitleBold".localized,
                isOn: SubtitleStyle.isBold
            ) {
                SubtitleStyle.isBold = $0
            }
        }
        return makeToggleCell(
            "settings.row.subtitleFollowSystem".localized,
            isOn: SubtitleStyle.followsSystem
        ) {
            SubtitleStyle.followsSystem = $0
        }
    }

    /// The plain on/off rows: one stored flag each.
    func makePlayerOptionCell(_ row: Row) -> UITableViewCell {
        guard let option = Self.toggleOptions[row] else {
            return UITableViewCell()
        }
        return makeToggleCell(
            option.title.localized,
            isOn: UserDefaults.standard.bool(forKey: option.key)
        ) {
            UserDefaults.standard.set($0, forKey: option.key)
        }
    }

    func handleSubtitleSelection(_ row: Row) -> Bool {
        guard let pick = optionPickers[row] else {
            return false
        }
        pick()
        return true
    }

    private func subtitleRowInfo(_ row: Row) -> (title: String, value: String)? {
        switch row {
        case .subtitleSize:
            let value = SubtitleStyle.percentTitle(SubtitleStyle.sizeScale)
            return ("player.subtitles.size", value)
        case .subtitleFont:
            let value = SubtitleStyle.fontTitle(SubtitleStyle.fontIndex)
            return ("settings.row.subtitleFont", value)
        case .subtitleColor:
            let value = SubtitleStyle.colorTitle(SubtitleStyle.colorIndex)
            return ("settings.row.subtitleColor", value)
        case .subtitleBackground:
            let value = SubtitleStyle.percentTitle(SubtitleStyle.backgroundOpacity)
            return ("settings.row.subtitleBackground", value)
        case .subtitleEdge:
            let value = SubtitleStyle.edgeTitle(SubtitleStyle.edge)
            return ("settings.row.subtitleEdge", value)
        default:
            return playerRowInfo(row)
        }
    }

    private func playerRowInfo(_ row: Row) -> (title: String, value: String)? {
        switch row {
        case .holdSpeed:
            let value = PlayerOptions.holdSpeedTitle(PlayerOptions.holdSpeed)
            return ("settings.row.holdSpeed", value)
        case .miniPlayerStyle:
            return ("settings.row.miniPlayer", MiniPlayerStyle.current.title)
        case .shortsQuality:
            let value = ShortsQuality.displayName(ShortsQuality.selected)
            return ("settings.row.shortsQuality", value)
        case .controlScale:
            return ("settings.row.controlScale", ControlScale.title(ControlScale.current))
        case .liveChatOpacity:
            let value = LiveChatOptions.opacityTitle(LiveChatOptions.opacity)
            return ("settings.row.liveChatOpacity", value)
        default:
            return nil
        }
    }

    private func pickTranslateLanguage() {
        let codes = AppLanguage.allCases.map(\.rawValue)
        showSubtitleChoices(
            "settings.row.translateLanguage",
            titles: codes.map { Self.languageName($0) }
        ) { index in
            CommentTranslator.language = codes[index]
        }
    }

    /// Takes effect the next time a video is opened.
    private func pickMiniPlayerStyle() {
        let choices = MiniPlayerStyle.allCases
        showSubtitleChoices("settings.row.miniPlayer", titles: choices.map(\.title)) { index in
            MiniPlayerStyle.current = choices[index]
        }
    }

    private func pickShortsQuality() {
        let choices = ShortsQuality.options
        showSubtitleChoices(
            "settings.row.shortsQuality",
            titles: choices.map { ShortsQuality.displayName($0) }
        ) { index in
            ShortsQuality.selected = choices[index]
        }
    }

    /// Applies to the open player at once.
    private func pickControlScale() {
        let choices = ControlScale.choices
        showSubtitleChoices(
            "settings.row.controlScale",
            titles: choices.map { ControlScale.title($0) }
        ) { index in
            ControlScale.current = choices[index]
        }
    }

    /// The open player picks it up on its next tick.
    private func pickLiveChatOpacity() {
        let choices = LiveChatOptions.opacityChoices
        showSubtitleChoices(
            "settings.row.liveChatOpacity",
            titles: choices.map { LiveChatOptions.opacityTitle($0) }
        ) { index in
            LiveChatOptions.opacity = choices[index]
        }
    }

    private func pickHoldSpeed() {
        let choices = PlayerOptions.holdSpeedChoices
        showSubtitleChoices(
            "settings.row.holdSpeed",
            titles: choices.map { PlayerOptions.holdSpeedTitle($0) }
        ) { index in
            PlayerOptions.holdSpeed = choices[index]
        }
    }

    private func pickSubtitleSize() {
        let choices = SubtitleStyle.sizeChoices
        showSubtitleChoices(
            "player.subtitles.size",
            titles: choices.map { SubtitleStyle.percentTitle($0) }
        ) { index in
            SubtitleStyle.sizeScale = choices[index]
        }
    }

    private func pickSubtitleFont() {
        let titles = SubtitleStyle.fontKeys.indices.map {
            SubtitleStyle.fontTitle($0)
        }
        showSubtitleChoices("settings.row.subtitleFont", titles: titles) { index in
            SubtitleStyle.fontIndex = index
        }
    }

    private func pickSubtitleColor() {
        let titles = SubtitleStyle.colorKeys.indices.map {
            SubtitleStyle.colorTitle($0)
        }
        showSubtitleChoices("settings.row.subtitleColor", titles: titles) { index in
            SubtitleStyle.colorIndex = index
        }
    }

    private func pickSubtitleBackground() {
        let choices = SubtitleStyle.opacityChoices
        showSubtitleChoices(
            "settings.row.subtitleBackground",
            titles: choices.map { SubtitleStyle.percentTitle($0) }
        ) { index in
            SubtitleStyle.backgroundOpacity = choices[index]
        }
    }

    private func pickSubtitleEdge() {
        let choices = SubtitleStyle.Edge.allCases
        showSubtitleChoices(
            "settings.row.subtitleEdge",
            titles: choices.map { SubtitleStyle.edgeTitle($0) }
        ) { index in
            SubtitleStyle.edge = choices[index]
        }
    }

    private func showSubtitleChoices(
        _ titleKey: String,
        titles: [String],
        apply: @escaping (Int) -> Void
    ) {
        let sheet = UIAlertController(
            title: titleKey.localized,
            message: nil,
            preferredStyle: .actionSheet
        )
        for (index, title) in titles.enumerated() {
            let action = UIAlertAction(title: title, style: .default) { [weak self] _ in
                apply(index)
                self?.reloadTable()
            }
            sheet.addAction(action)
        }
        sheet.addAction(
            UIAlertAction(title: "common.cancel".localized, style: .cancel)
        )
        configureCenteredPopover(sheet)
        present(sheet, animated: true)
    }
}
