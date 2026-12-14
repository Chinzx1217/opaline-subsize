import Foundation

// MARK: - Writing in a live chat
//
// A chat message goes to `live_chat/send_message` with the account's
// bearer, in the body YouTube.js sends (checked against its source,
// 2026-12): `params`, `richMessage.textSegments[].text`, `clientMessageId`.
//
// The params are `LiveMessageParams` — `{1: {5: {1: channelId, 2:
// videoId}}, 2: 1, 3: 4}` — as base64 of the percent-encoded base64, again
// as YouTube.js builds them; the endpoint takes them (it answers 401 "sign
// in" for these and 400 for anything else, whatever the client). When the
// signed-in chat names params of its own (its input box carries a
// `sendLiveChatMessageEndpoint`) those are tried first.
//
// Which client YouTube takes this request from with a TV sign-in's token
// cannot be seen without one, so `sendLiveChatMessage` tries them in turn.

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

    /// The requests of one message, in the order they are tried; all carry
    /// the same client message id.
    static func liveChatSendSteps(server: String?, local: String?, text: String) -> [SignedStep] {
        let messageId = UUID().uuidString.lowercased()
        let fields: (String) -> [String: Any] = { params in
            [
                "params": params,
                "richMessage": ["textSegments": [["text": text]]],
                "clientMessageId": messageId
            ]
        }
        var steps: [SignedStep] = []
        if let server, server != local {
            steps.append(SignedStep(client: .tv, fields: fields(server)))
        }
        if let local {
            let clients: [SignedClient] = [.tv, .web, .android]
            steps += clients.map { SignedStep(client: $0, fields: fields(local)) }
        }
        return steps
    }

    static func loggedSendOutcome(_ json: [String: Any]) -> LiveChatSendOutcome {
        let outcome = liveChatSendOutcome(in: json)
        let keys = json.keys.sorted().joined(separator: ",")
        AppLog.innertube(
            "liveChatSend: sent=\(outcome.isSent) lines=\(outcome.messages.count)"
                + " refusal=\(outcome.refusal ?? "-") keys=\(keys)"
        )
        return outcome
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

    /// Tries, in order: the chat's own params as the TV client (when it
    /// named any), then the params built here as the TV client, as WEB
    /// (the client YouTube.js sends this request as) and as ANDROID — all
    /// with the account's bearer and the same client message id. The first
    /// one YouTube answers with a 2xx ends it; a refused one cannot have
    /// been posted, so going on never sends the text twice.
    func sendLiveChatMessage(
        serverParams: String?,
        localParams: String?,
        text: String,
        completion: @escaping (Result<LiveChatSendOutcome, SignedFailure>) -> Void
    ) {
        let steps = Self.liveChatSendSteps(server: serverParams, local: localParams, text: text)
        var own = "no"
        if let serverParams {
            own = serverParams == localParams ? "same as local" : "yes"
        }
        let local = localParams == nil ? "no" : "yes"
        AppLog.innertube("liveChatSend: chat's own params=\(own) local params=\(local)")
        guard !steps.isEmpty else {
            completion(.failure(SignedFailure(reason: "no channel id to address the chat with")))
            return
        }
        let path = InnertubeEndpoint.liveChatSend
        signedPost(path: path, steps: steps, tag: "liveChatSend") { result in
            completion(result.map(Self.loggedSendOutcome))
        }
    }
}
