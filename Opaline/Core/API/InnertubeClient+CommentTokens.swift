import Foundation

// MARK: - Reading the TV renderers

extension InnertubeClient {
    /// A 200 can still be a refusal: YouTube then answers with an error
    /// action (a toast) instead of the new comment.
    static func isRefusal(_ json: [String: Any]) -> Bool {
        json["error"] != nil || deepValue("showErrorAction", in: json) != nil
    }

    /// The comment with this id, else the first one — a linked comment
    /// always comes back first.
    static func commentRenderer(id: String, in json: [String: Any]) -> [String: Any]? {
        var found: [[String: Any]] = []
        collect("commentRenderer", in: json, into: &found, depth: 0)
        return found.first { ($0["commentId"] as? String) == id } ?? found.first
    }

    static func tokens(in renderer: [String: Any]) -> CommentActionTokens? {
        let buttons = renderer["actionButtons"]
        let like = deepValue("likeButton", in: buttons)
        let dislike = deepValue("dislikeButton", in: buttons)
        var tokens = CommentActionTokens()
        tokens.like = actionToken(in: deepValue("defaultServiceEndpoint", in: like))
        tokens.unlike = actionToken(in: deepValue("toggledServiceEndpoint", in: like))
        tokens.dislike = actionToken(in: deepValue("defaultServiceEndpoint", in: dislike))
        tokens.undislike = actionToken(in: deepValue("toggledServiceEndpoint", in: dislike))
        tokens.replyParams = deepString("createReplyParams", in: renderer)
        let hasAny = [tokens.like, tokens.dislike, tokens.replyParams].contains { $0 != nil }
        return hasAny ? tokens : nil
    }

    static func actionToken(in value: Any?) -> String? {
        deepString("action", in: deepValue("performCommentActionEndpoint", in: value))
    }

    static func deepString(_ key: String, in value: Any?) -> String? {
        deepValue(key, in: value) as? String
    }

    /// First value under `key` anywhere below `value`, depth-first.
    static func deepValue(_ key: String, in value: Any?, depth: Int = 0) -> Any? {
        guard depth < 40 else {
            return nil
        }
        if let dict = value as? [String: Any] {
            if let hit = dict[key] {
                return hit
            }
            return dict.values.lazy.compactMap { deepValue(key, in: $0, depth: depth + 1) }.first
        }
        if let array = value as? [Any] {
            return array.lazy.compactMap { deepValue(key, in: $0, depth: depth + 1) }.first
        }
        return nil
    }

    static func collect(
        _ key: String,
        in value: Any,
        into found: inout [[String: Any]],
        depth: Int
    ) {
        guard depth < 40 else {
            return
        }
        if let dict = value as? [String: Any] {
            if let hit = dict[key] as? [String: Any] {
                found.append(hit)
            }
            dict.values.forEach { collect(key, in: $0, into: &found, depth: depth + 1) }
        } else if let array = value as? [Any] {
            array.forEach { collect(key, in: $0, into: &found, depth: depth + 1) }
        }
    }
}
