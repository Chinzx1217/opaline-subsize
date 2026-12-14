import Foundation

// MARK: - Deleting one's own chat message or comment
//
// Only with what YouTube itself offers for the item, never with an action
// built here: a made-up action token could do something else entirely.
//
// A chat message: its `contextMenuEndpoint` params go to
// `live_chat/get_item_context_menu` (YouTube.js: the endpoint's params in
// the body), the answer's menu has an item with the DELETE icon for a
// message one may remove, and that item's endpoint (`live_chat/moderate`
// with its own params) removes it. Seen without an account: the WEB client
// answers the menu request, TVHTML5 refuses it, so WEB goes first.
//
// A comment: the delete item of its menu carries a
// `performCommentActionEndpoint` action for `comment/perform_comment_action`,
// the request the likes already use. Whether the TV client hands that item
// to a TV sign-in is not known; when it does not, the failure says so.

extension InnertubeEndpoint {
    static let liveChatItemMenu = "/live_chat/get_item_context_menu"
    static let liveChatModerate = "/live_chat/moderate"
}

extension InnertubeClient {
    /// The names a delete item goes by: the TV comment renderer says
    /// TRASH (seen on the device), the web menus DELETE.
    private static let deleteIcons = ["DELETE", "TRASH", "REMOVE"]
    private static let menuClients: [SignedClient] = [.web, .android, .tv]

    /// The first menu item (any dictionary with an `icon`) of this icon
    /// type, anywhere below `value`.
    static func menuItem(icon: String, in value: Any?, depth: Int = 0) -> [String: Any]? {
        guard depth < 40 else {
            return nil
        }
        var children: [Any] = []
        if let dict = value as? [String: Any] {
            let type = (dict["icon"] as? [String: Any])?["iconType"] as? String
            if type == icon {
                return dict
            }
            children = Array(dict.values)
        } else if let array = value as? [Any] {
            children = array
        }
        for child in children {
            if let hit = menuItem(icon: icon, in: child, depth: depth + 1) {
                return hit
            }
        }
        return nil
    }

    /// Every icon type below `value`: what a menu did offer, for the log.
    static func iconTypes(in value: Any?, depth: Int = 0) -> [String] {
        guard depth < 40 else {
            return []
        }
        if let dict = value as? [String: Any] {
            let own = (dict["iconType"] as? String).map { [$0] } ?? []
            return own + dict.values.flatMap { iconTypes(in: $0, depth: depth + 1) }
        }
        if let array = value as? [Any] {
            return array.flatMap { iconTypes(in: $0, depth: depth + 1) }
        }
        return []
    }

    /// The delete item of a menu, whichever of its names it goes by.
    static func deleteItem(in value: Any?) -> [String: Any]? {
        for icon in deleteIcons {
            if let item = menuItem(icon: icon, in: value) {
                return item
            }
        }
        return nil
    }

    /// The comment's own delete action, when its renderer offers one. It
    /// is looked for anywhere below the item: behind a confirm dialog it
    /// sits on the dialog's confirm button.
    static func deleteAction(in renderer: [String: Any]) -> String? {
        actionToken(in: deleteItem(in: renderer))
    }

    /// A 2xx can still be a no: the words YouTube put in it, or nil when
    /// it is a plain yes.
    static func refusal(in json: [String: Any]) -> String? {
        let shown = deepValue("errorMessage", in: json) ?? deepValue("showErrorAction", in: json)
        guard shown != nil || isRefusal(json) else {
            return nil
        }
        let text = deepString("simpleText", in: shown) ?? deepString("text", in: shown)
        return text ?? "refused without a reason"
    }

    private static func steps(_ fields: [String: Any], clients: [SignedClient]) -> [SignedStep] {
        clients.map { SignedStep(client: $0, fields: fields) }
    }

    /// `menuParams`: the message's own `contextMenuEndpoint` params.
    func deleteLiveChatMessage(
        menuParams: String,
        completion: @escaping (Result<Void, SignedFailure>) -> Void
    ) {
        let menuSteps = Self.steps(["params": menuParams], clients: Self.menuClients)
        signedPost(
            path: InnertubeEndpoint.liveChatItemMenu,
            steps: menuSteps,
            tag: "liveChatMenu"
        ) { [weak self] result in
            guard let self, case .success(let json) = result else {
                completion(.failure(result.failure ?? SignedFailure(reason: "cancelled")))
                return
            }
            let item = Self.deleteItem(in: json)
            let endpoint = Self.deepValue("moderateLiveChatEndpoint", in: item)
            guard let params = Self.deepString("params", in: endpoint) else {
                let icons = Self.iconTypes(in: json).joined(separator: ",")
                AppLog.innertube("liveChatMenu: no delete item, icons=[\(icons)]")
                let reason = "the message's menu has no delete (it offers: \(icons))"
                completion(.failure(SignedFailure(reason: reason)))
                return
            }
            self.confirmWrite(
                path: InnertubeEndpoint.liveChatModerate,
                steps: Self.steps(["params": params], clients: Self.menuClients),
                tag: "liveChatDelete",
                completion: completion
            )
        }
    }

    func deleteComment(
        videoId: String,
        commentId: String,
        completion: @escaping (Result<Void, SignedFailure>) -> Void
    ) {
        lookUpCommentTokens(videoId: videoId, commentId: commentId) { [weak self] tokens in
            // The lookup falls back to the first comment it finds: never
            // act on a delete that belongs to another one.
            let own = tokens?.commentId == commentId ? tokens : nil
            guard let self, let action = own?.delete else {
                let offered = own?.icons.joined(separator: ",") ?? "comment not found"
                AppLog.innertube("commentDelete: no delete action, icons=[\(offered)]")
                let reason = "YouTube's TV sign-in offers no delete here (it offers: \(offered))"
                completion(.failure(SignedFailure(reason: reason)))
                return
            }
            self.confirmWrite(
                path: InnertubeEndpoint.commentAction,
                steps: Self.steps(["actions": [action]], clients: [.tv]),
                tag: "commentDelete",
                completion: completion
            )
        }
    }

    /// A write whose 2xx answer is only checked for a refusal.
    private func confirmWrite(
        path: String,
        steps: [SignedStep],
        tag: String,
        completion: @escaping (Result<Void, SignedFailure>) -> Void
    ) {
        signedPost(path: path, steps: steps, tag: tag) { result in
            completion(result.flatMap { json -> Result<Void, SignedFailure> in
                guard let refusal = Self.refusal(in: json) else {
                    return .success(())
                }
                AppLog.innertube("\(tag): refused in a 2xx: \(refusal)")
                return .failure(SignedFailure(reason: refusal))
            })
        }
    }
}

private extension Result {
    var failure: Failure? {
        guard case .failure(let error) = self else {
            return nil
        }
        return error
    }
}
