import Foundation

// MARK: - Writing in a live chat
//
// Like every other write, a chat message goes out as TVHTML5 with the
// account's bearer (the WEB client refuses a TV sign-in's token), to
// `live_chat/send_message`. What a signed-out client can see of that
// endpoint is only that it exists; the body is the one YouTube.js sends.
//
// The params come from the chat itself when the signed-in chat names them
// (its input box carries a `sendLiveChatMessageEndpoint`); the TV chat has
// been seen without any input box, and then they are built here, in the
// layout YouTube.js builds: `{1: {5: {1: channelId, 2: videoId}}, 2: 1,
// 3: 4}`, base64 of the percent-encoded base64.

/// What the signed-in chat says about writing in it.
struct LiveChatSendInfo {
    /// The server's own params for a message, when it names them.
    var params: String?
    /// Why this account cannot write here (members only, chat off, …), in
    /// YouTube's words.
    var restriction: String?
}

/// How sending one message went.
struct LiveChatSendOutcome {
    /// The message as the chat now carries it.
    let messages: [LiveChatMessage]
    let isSent: Bool
    /// YouTube's reason when it was not, if it gave one.
    let refusal: String?
}

extension InnertubeEndpoint {
    static let liveChatSend = "/live_chat/send_message"
}

extension InnertubeClient {
    /// YouTube's own limit for one chat message.
    static let liveChatMaxLength = 200

    static func liveChatSendParams(channelId: String, videoId: String) -> String {
        let ids = protoMessage([
            protoString(field: 1, value: channelId),
            protoString(field: 2, value: videoId)
        ])
        let data = protoMessage([
            protoMessage(field: 1, value: protoMessage(field: 5, value: ids)),
            protoInt32(field: 2, value: 1),
            protoInt32(field: 3, value: 4)
        ])
        let inner = percentEncode(data.base64EncodedString())
        return Data(inner.utf8).base64EncodedString()
    }

    static func liveChatSendInfo(in json: [String: Any]) -> LiveChatSendInfo {
        var info = LiveChatSendInfo()
        let endpoint = firstDict("sendLiveChatMessageEndpoint", in: json, depth: 0)
        info.params = endpoint?["params"] as? String
        let key = "liveChatRestrictedParticipationRenderer"
        if info.params == nil, let restricted = firstDict(key, in: json, depth: 0) {
            let text = messageText(restricted["message"])
            info.restriction = text.isEmpty ? simpleText(from: restricted["message"]) : text
        }
        return info
    }

    static func liveChatSendOutcome(in json: [String: Any]) -> LiveChatSendOutcome {
        // An answer without an error is a message sent, whether or not it
        // carries the new chat line: saying "failed" for one that went
        // through would have it sent twice.
        let shown = deepValue("errorMessage", in: json)
            ?? deepValue("showErrorAction", in: json)
        guard shown != nil || isRefusal(json) else {
            let actions = json["actions"] as? [[String: Any]] ?? []
            let messages = actions.flatMap(chatMessages)
            return LiveChatSendOutcome(messages: messages, isSent: true, refusal: nil)
        }
        let error = json["error"] as? [String: Any]
        let status = error?["message"] as? String
        let reason = deepString("simpleText", in: shown) ?? deepString("text", in: shown)
        return LiveChatSendOutcome(messages: [], isSent: false, refusal: reason ?? status)
    }

    /// Asks the chat, as the signed-in account, whether and how it can be
    /// written in. Nil when it could not be asked; calls back on the main
    /// queue.
    func fetchLiveChatSendInfo(
        continuation: String,
        completion: @escaping (LiveChatSendInfo?) -> Void
    ) {
        OAuthClient.shared.validToken { [weak self] result in
            guard let self, case .success(let token) = result else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            var body = self.tvContext
            body[JSONKey.continuation] = continuation
            self.execute(
                urlString: "\(self.baseURL)\(InnertubeEndpoint.liveChat)",
                body: body,
                headers: self.authHeaders(token: token),
                logTag: "liveChatSendInfo"
            ) { json -> LiveChatSendInfo? in
                Self.liveChatSendInfo(in: json)
            } completion: { outcome in
                DispatchQueue.main.async { completion(try? outcome.get()) }
            }
        }
    }

    /// Calls back on the main queue; a failure is the request itself not
    /// getting through.
    func sendLiveChatMessage(
        params: String,
        text: String,
        completion: @escaping (Result<LiveChatSendOutcome, Error>) -> Void
    ) {
        OAuthClient.shared.validToken { [weak self] result in
            guard let self, case .success(let token) = result else {
                DispatchQueue.main.async { completion(.failure(APIError.invalidResponse)) }
                return
            }
            var body = self.tvContext
            body["params"] = params
            body["richMessage"] = ["textSegments": [["text": text]]]
            body["clientMessageId"] = UUID().uuidString
            self.execute(
                urlString: "\(self.baseURL)\(InnertubeEndpoint.liveChatSend)",
                body: body,
                headers: self.authHeaders(token: token),
                logTag: "liveChatSend"
            ) { json -> LiveChatSendOutcome? in
                Self.liveChatSendOutcome(in: json)
            } completion: { outcome in
                DispatchQueue.main.async { completion(outcome) }
            }
        }
    }
}
