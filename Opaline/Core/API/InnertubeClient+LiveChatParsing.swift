import Foundation

// MARK: - Live chat: reading the answers

extension InnertubeClient {
    /// The renderers a chat line can come in: a plain message, a Super
    /// Chat, a membership notice and a paid sticker.
    private static let chatRendererKeys = [
        "liveChatTextMessageRenderer",
        "liveChatPaidMessageRenderer",
        "liveChatMembershipItemRenderer",
        "liveChatPaidStickerRenderer"
    ]
    private static let membershipKey = "liveChatMembershipItemRenderer"
    /// YouTube's green for a membership notice, which names no colour.
    private static let membershipColor = 0xFF0F9D58

    static func liveChatStart(in json: [String: Any]) -> LiveChatStart? {
        // Where the web page keeps it; anywhere else only if it is not there.
        let page = (json["contents"] as? [String: Any])?["twoColumnWatchNextResults"]
        let bar = (page as? [String: Any])?["conversationBar"] as? [String: Any]
        let known = bar?["liveChatRenderer"] as? [String: Any]
        guard let renderer = known ?? firstDict("liveChatRenderer", in: json, depth: 0),
              let entries = renderer["continuations"] as? [[String: Any]],
              let token = nextChatToken(entries)
        else {
            return nil
        }
        var start = LiveChatStart(
            continuation: token,
            isReplay: renderer["isReplay"] as? Bool == true
        )
        let owner = firstDict("videoOwnerRenderer", in: json, depth: 0)
        start.channelId = deepString("browseId", in: owner)
        return start
    }

    static func parseLiveChat(_ json: [String: Any]) -> LiveChatPage? {
        let contents = json["continuationContents"] as? [String: Any]
        guard let chat = contents?["liveChatContinuation"] as? [String: Any] else {
            return nil
        }
        let actions = chat["actions"] as? [[String: Any]] ?? []
        let entries = chat["continuations"] as? [[String: Any]] ?? []
        let timing = entries.first?.values.first as? [String: Any]
        let waitMs = (timing?["timeoutMs"] as? Int) ?? 5_000
        return LiveChatPage(
            messages: actions.flatMap(chatMessages),
            continuation: nextChatToken(entries),
            wait: Double(waitMs) / 1_000
        )
    }

    /// The continuation that carries on from this page. A replay also
    /// offers one for jumping to another position; that is not the next
    /// page, and the last page of a replay has nothing else.
    private static func nextChatToken(_ entries: [[String: Any]]) -> String? {
        for entry in entries where entry["playerSeekContinuationData"] == nil {
            for value in entry.values {
                if let token = (value as? [String: Any])?["continuation"] as? String {
                    return token
                }
            }
        }
        return nil
    }

    /// One action of a live chat is one message; one of a replay wraps
    /// the messages written at the same moment of the video.
    static func chatMessages(_ action: [String: Any]) -> [LiveChatMessage] {
        guard let replay = action["replayChatItemAction"] as? [String: Any] else {
            return chatMessage(action, offset: nil).map { [$0] } ?? []
        }
        let stamp = replay["videoOffsetTimeMsec"]
        let offsetMs = (stamp as? String).flatMap { Double($0) } ?? (stamp as? Double) ?? 0
        let inner = replay["actions"] as? [[String: Any]] ?? []
        return inner.compactMap { chatMessage($0, offset: offsetMs / 1_000) }
    }

    private static func chatMessage(
        _ action: [String: Any],
        offset: Double?
    ) -> LiveChatMessage? {
        let add = action["addChatItemAction"] as? [String: Any]
        guard let item = add?["item"] as? [String: Any],
              let key = chatRendererKeys.first(where: { item[$0] != nil }),
              let renderer = item[key] as? [String: Any],
              let id = renderer["id"] as? String
        else {
            return nil
        }
        let amount = simpleText(from: renderer["purchaseAmountText"])
        var text = messageText(renderer["message"])
        if text.isEmpty, key == membershipKey {
            text = simpleText(from: renderer["headerSubtext"]) ?? ""
        }
        guard !text.isEmpty || amount != nil else {
            return nil
        }
        var message = LiveChatMessage(
            id: id,
            author: simpleText(from: renderer["authorName"]) ?? "",
            text: text,
            amount: amount
        )
        message.offset = offset
        message.authorChannelId = renderer["authorExternalChannelId"] as? String
        message.menuParams = deepString("params", in: renderer["contextMenuEndpoint"])
        message.avatarURL = chatAvatar(renderer["authorPhoto"])
        applyBadges(renderer["authorBadges"], to: &message)
        applyCardColors(renderer, isMembership: key == membershipKey, to: &message)
        return message
    }

    /// The largest of the author's pictures: still a small one.
    private static func chatAvatar(_ value: Any?) -> URL? {
        let thumbnails = (value as? [String: Any])?["thumbnails"] as? [[String: Any]]
        guard var link = thumbnails?.last?["url"] as? String else {
            return nil
        }
        if link.hasPrefix("//") {
            link = "https:" + link
        }
        return URL(string: link)
    }

    private static func applyBadges(_ value: Any?, to message: inout LiveChatMessage) {
        for badge in value as? [[String: Any]] ?? [] {
            let info = badge["liveChatAuthorBadgeRenderer"] as? [String: Any]
            let icon = (info?["icon"] as? [String: Any])?["iconType"] as? String
            var role = LiveChatMessage.Role.viewer
            switch icon ?? "" {
            case "OWNER":
                role = .owner
            case "MODERATOR":
                role = .moderator
            case "VERIFIED":
                message.isVerified = true
            default:
                // A channel's own badge picture: a member.
                role = info?["customThumbnail"] == nil ? .viewer : .member
            }
            if role.rawValue > message.role.rawValue {
                message.role = role
            }
        }
    }

    private static func applyCardColors(
        _ renderer: [String: Any],
        isMembership: Bool,
        to message: inout LiveChatMessage
    ) {
        if isMembership {
            message.headerColor = membershipColor
            message.bodyColor = membershipColor
            return
        }
        let body = renderer["bodyBackgroundColor"] ?? renderer["backgroundColor"]
        let header = renderer["headerBackgroundColor"] ?? renderer["moneyChipBackgroundColor"]
        message.bodyColor = body as? Int
        message.headerColor = header as? Int ?? message.bodyColor
    }

    /// Text runs, with each emoji as its character (or its `:name:` when it
    /// is a channel's own picture emoji).
    static func messageText(_ value: Any?) -> String {
        let runs = (value as? [String: Any])?["runs"] as? [[String: Any]] ?? []
        return runs.map(runText).joined()
    }

    private static func runText(_ run: [String: Any]) -> String {
        if let text = run["text"] as? String {
            return text
        }
        let emoji = run["emoji"] as? [String: Any]
        if emoji?["isCustomEmoji"] as? Bool == true {
            return (emoji?["shortcuts"] as? [String])?.first ?? ""
        }
        return emoji?["emojiId"] as? String ?? ""
    }

    static func firstDict(_ key: String, in value: Any, depth: Int) -> [String: Any]? {
        guard depth < 30 else {
            return nil
        }
        if let dict = value as? [String: Any] {
            if let hit = dict[key] as? [String: Any] {
                return hit
            }
            return dict.values.lazy.compactMap { firstDict(key, in: $0, depth: depth + 1) }.first
        }
        if let array = value as? [Any] {
            return array.lazy.compactMap { firstDict(key, in: $0, depth: depth + 1) }.first
        }
        return nil
    }
}
