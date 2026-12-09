import UIKit

// MARK: - Subtitle style settings

extension SettingsViewController {
    private static let toggleOptions: [Row: (key: String, title: String)] = [
        .padFullscreen: (PlayerOptions.padFullscreenKey, "settings.row.padFullscreen"),
        .hideRelated: (PlayerOptions.hideRelatedKey, "settings.row.hideRelated"),
        .channelSpeed: (ChannelSpeedStore.enabledKey, "settings.row.channelSpeed"),
        .limit30fps: (PlayerOptions.limit30Key, "settings.row.limit30fps"),
        .swipeLevels: (PlayerOptions.swipeLevelsKey, "settings.row.swipeLevels"),
        .dragSeek: (PlayerOptions.dragSeekKey, "settings.row.dragSeek"),
        .volumeBalance: (VolumeBalance.enabledKey, "settings.row.volumeBalance"),
        .rememberSpeed: (PlayerOptions.rememberSpeedKey, "settings.row.rememberSpeed")
    ]

    /// The own choices show only while the system style is not followed.
    var subtitleRows: [Row] {
        if SubtitleStyle.followsSystem {
            return [.subtitleFollowSystem]
        }
        return [
            .subtitleFollowSystem, .subtitleSize, .subtitleColor,
            .subtitleBackground, .subtitleEdge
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
        return makeToggleCell(
            "settings.row.subtitleFollowSystem".localized,
            isOn: SubtitleStyle.followsSystem
        ) { [weak self] isOn in
            SubtitleStyle.followsSystem = isOn
            self?.reloadTable()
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
        switch row {
        case .subtitleSize:
            pickSubtitleSize()
        case .subtitleColor:
            pickSubtitleColor()
        case .subtitleBackground:
            pickSubtitleBackground()
        case .subtitleEdge:
            pickSubtitleEdge()
        case .translateLanguage:
            pickTranslateLanguage()
        case .holdSpeed:
            pickHoldSpeed()
        case .miniPlayerStyle:
            pickMiniPlayerStyle()
        default:
            return false
        }
        return true
    }

    private func subtitleRowInfo(_ row: Row) -> (title: String, value: String)? {
        switch row {
        case .subtitleSize:
            let value = SubtitleStyle.percentTitle(SubtitleStyle.sizeScale)
            return ("player.subtitles.size", value)
        case .subtitleColor:
            let value = SubtitleStyle.colorTitle(SubtitleStyle.colorIndex)
            return ("settings.row.subtitleColor", value)
        case .subtitleBackground:
            let value = SubtitleStyle.percentTitle(SubtitleStyle.backgroundOpacity)
            return ("settings.row.subtitleBackground", value)
        case .subtitleEdge:
            let value = SubtitleStyle.edgeTitle(SubtitleStyle.edge)
            return ("settings.row.subtitleEdge", value)
        case .holdSpeed:
            let value = PlayerOptions.holdSpeedTitle(PlayerOptions.holdSpeed)
            return ("settings.row.holdSpeed", value)
        case .miniPlayerStyle:
            return ("settings.row.miniPlayer", MiniPlayerStyle.current.title)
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
