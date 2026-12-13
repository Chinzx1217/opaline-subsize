import Foundation

// MARK: - Live chat
//
// The chat of a live stream, read the way the web player reads it: the
// watch page's `liveChatRenderer` names the first continuation, and
// `live_chat/get_live_chat` answers with the newest messages plus the next
// continuation and how long to wait before asking again.

struct LiveChatMessage {
    let id: String
    let author: String
    let text: String
    /// "$5.00" on a Super Chat; nil on a plain message.
    let amount: String?
}

struct LiveChatPage {
    let messages: [LiveChatMessage]
    let continuation: String?
    /// Server-chosen wait before the next poll, in seconds.
    let wait: Double
}

extension InnertubeEndpoint {
    static let liveChat = "/live_chat/get_live_chat"
}

extension InnertubeClient {
    static let liveChatReader = InnertubeClient()

    /// The first chat continuation from the WEB watch page; nil when the
    /// video has no chat (not live, chat off, or a replay).
    func fetchLiveChatStart(
        videoId: String,
        completion: @escaping (String?) -> Void
    ) {
        var body = webContext
        body["videoId"] = videoId
        execute(
            urlString: "\(baseURL)\(InnertubeEndpoint.next)",
            body: body,
            headers: Self.liveChatHeaders,
            logTag: "liveChatStart(\(videoId))"
        ) { json -> String? in
            Self.liveChatStart(in: json)
        } completion: { result in
            DispatchQueue.main.async { completion(try? result.get()) }
        }
    }

    func fetchLiveChat(
        continuation: String,
        completion: @escaping (Result<LiveChatPage, Error>) -> Void
    ) {
        var body = webContext
        body[JSONKey.continuation] = continuation
        execute(
            urlString: "\(baseURL)\(InnertubeEndpoint.liveChat)",
            body: body,
            headers: Self.liveChatHeaders,
            logTag: "liveChat"
        ) { json -> LiveChatPage? in
            Self.parseLiveChat(json)
        } completion: { result in
            DispatchQueue.main.async { completion(result) }
        }
    }
}

private extension InnertubeClient {
    static var liveChatHeaders: [String: String] {
        [
            HTTPHeader.contentType: HTTPHeaderValue.contentTypeJSON,
            HTTPHeader.xYoutubeClientName: InnertubeContexts.webClientHeaderName,
            HTTPHeader.xYoutubeClientVersion: InnertubeContexts.webClientVersion
        ]
    }

    static func liveChatStart(in json: [String: Any]) -> String? {
        guard let renderer = firstDict("liveChatRenderer", in: json, depth: 0),
              renderer["isReplay"] as? Bool != true,
              let entries = renderer["continuations"] as? [[String: Any]]
        else {
            return nil
        }
        return entries.lazy.compactMap(continuationString).first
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
            messages: actions.compactMap(chatMessage),
            continuation: entries.lazy.compactMap(continuationString).first,
            wait: Double(waitMs) / 1_000
        )
    }

    /// `{invalidation|timed|reload}ContinuationData.continuation`.
    static func continuationString(_ entry: [String: Any]) -> String? {
        entry.values.lazy.compactMap { ($0 as? [String: Any])?["continuation"] as? String }.first
    }

    static func chatMessage(_ action: [String: Any]) -> LiveChatMessage? {
        let add = action["addChatItemAction"] as? [String: Any]
        guard let item = add?["item"] as? [String: Any] else {
            return nil
        }
        let renderer = (item["liveChatTextMessageRenderer"] as? [String: Any])
            ?? (item["liveChatPaidMessageRenderer"] as? [String: Any])
        guard let renderer, let id = renderer["id"] as? String else {
            return nil
        }
        let amount = simpleText(from: renderer["purchaseAmountText"])
        let text = messageText(renderer["message"])
        guard !text.isEmpty || amount != nil else {
            return nil
        }
        return LiveChatMessage(
            id: id,
            author: simpleText(from: renderer["authorName"]) ?? "",
            text: text,
            amount: amount
        )
    }

    /// Text runs, with each emoji as its character (or its `:name:` when it
    /// is a channel's own picture emoji).
    static func messageText(_ value: Any?) -> String {
        let runs = (value as? [String: Any])?["runs"] as? [[String: Any]] ?? []
        return runs.map(runText).joined()
    }

    static func runText(_ run: [String: Any]) -> String {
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
