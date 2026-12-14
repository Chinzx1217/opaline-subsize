import Foundation

// MARK: - Writing comments, replying, liking and disliking
//
// The account is a TV sign-in, and the WEB client refuses its token, so
// every write goes out as TVHTML5 with the bearer — the route SmartTube's
// core uses for the same token (MediaServiceCore #40): `create_comment`
// with locally built params, and likes through the action tokens the TV
// client attaches to a comment's detail view. The comment list itself is
// read anonymously as WEB and carries no usable tokens, so a vote first
// asks the TV client for that one comment.

/// What YouTube said of a comment or reply just posted, as far as it did.
struct PostedComment {
    var id: String?
    var authorChannelId: String?
    var avatarURL: String?
}

/// Which of a comment's four votes to send.
enum CommentVote {
    case like, unlike, dislike, undislike
}

/// The opaque tokens the TV client hands out for one comment.
struct CommentActionTokens {
    var like: String?
    var unlike: String?
    var dislike: String?
    var undislike: String?
    var replyParams: String?
    /// Offered on one's own comment only, if at all.
    var delete: String?
    /// Every icon the renderer carried: what it did offer, for the log.
    var icons: [String] = []
    /// The comment these belong to: a lookup can come back with another.
    var commentId: String?

    func action(for vote: CommentVote) -> String? {
        switch vote {
        case .like:
            return like
        case .unlike:
            return unlike
        case .dislike:
            return dislike
        case .undislike:
            return undislike
        }
    }
}

extension InnertubeEndpoint {
    static let commentReply = "/comment/create_comment_reply"
    static let commentAction = "/comment/perform_comment_action"
}

extension InnertubeClient {
    /// One client for the writes, so no screen has to own one.
    static let commentWriter = InnertubeClient()
    /// Tokens already looked up, by comment id: a like followed by an
    /// unlike needs no second lookup.
    private static var tokenCache: [String: CommentActionTokens] = [:]

    /// `{2: videoId, 5: {1: 0}, 10: 7}` — the layout YouTube.js and
    /// SmartTube both send, byte-checked against a captured request.
    static func createCommentParams(videoId: String) -> String {
        let data = protoMessage([
            protoString(field: 2, value: videoId),
            protoMessage(field: 5, value: protoInt32(field: 1, value: 0)),
            protoInt32(field: 10, value: 7)
        ])
        return percentEncode(data.base64EncodedString())
    }

    /// The same layout plus the parent at field 4; only used when the TV
    /// renderer did not hand over its own reply params.
    static func createReplyParams(videoId: String, commentId: String) -> String {
        let data = protoMessage([
            protoString(field: 2, value: videoId),
            protoString(field: 4, value: commentId),
            protoMessage(field: 5, value: protoInt32(field: 1, value: 0)),
            protoInt32(field: 10, value: 7)
        ])
        return percentEncode(data.base64EncodedString())
    }

    func postComment(
        videoId: String,
        text: String,
        completion: @escaping (Result<PostedComment, Error>) -> Void
    ) {
        let fields: [String: Any] = [
            "createCommentParams": Self.createCommentParams(videoId: videoId),
            "commentText": text
        ]
        sendCommentWrite(path: InnertubeEndpoint.commentCreate, fields: fields) { result in
            completion(result.map(Self.postedComment))
        }
    }

    /// Replies always go to the top-level comment: YouTube threads are one
    /// level deep, and a reply's id is `parent.reply`.
    func postReply(
        videoId: String,
        commentId: String,
        text: String,
        completion: @escaping (Result<PostedComment, Error>) -> Void
    ) {
        let parentId = commentId.split(separator: ".").first.map(String.init) ?? commentId
        lookUpCommentTokens(videoId: videoId, commentId: parentId) { [weak self] tokens in
            let params = tokens?.replyParams
                ?? Self.createReplyParams(videoId: videoId, commentId: parentId)
            let fields: [String: Any] = ["createReplyParams": params, "commentText": text]
            self?.sendCommentWrite(path: InnertubeEndpoint.commentReply, fields: fields) { result in
                completion(result.map(Self.postedComment))
            }
        }
    }

    func voteComment(
        videoId: String,
        commentId: String,
        vote: CommentVote,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        lookUpCommentTokens(videoId: videoId, commentId: commentId) { [weak self] tokens in
            guard let self, let action = tokens?.action(for: vote) else {
                completion(.failure(APIError.invalidResponse))
                return
            }
            self.sendCommentWrite(
                path: InnertubeEndpoint.commentAction,
                fields: ["actions": [action]]
            ) { result in
                completion(result.map { _ in })
            }
        }
    }
}

// MARK: - Token lookup

extension InnertubeClient {
    /// Asks the TV client for the comment (the comments token with the
    /// comment linked, as `&lc=` does), then for its detail view when the
    /// list row itself carries no buttons. Calls back on the main queue.
    func lookUpCommentTokens(
        videoId: String,
        commentId: String,
        completion: @escaping (CommentActionTokens?) -> Void
    ) {
        if let cached = Self.tokenCache[commentId] {
            completion(cached)
            return
        }
        let finish: (CommentActionTokens?) -> Void = { tokens in
            DispatchQueue.main.async {
                if let tokens {
                    Self.tokenCache[commentId] = tokens
                }
                completion(tokens)
            }
        }
        let first = Self.buildCommentsContinuation(
            videoId: videoId, sortBy: 0, commentId: commentId
        )
        tvNext(continuation: first) { [weak self] json in
            let renderer = json.flatMap { Self.commentRenderer(id: commentId, in: $0) }
            let tokens = renderer.flatMap { Self.tokens(in: $0) }
            guard tokens == nil, let self, let renderer else {
                finish(tokens)
                return
            }
            self.lookUpDetailTokens(renderer: renderer, commentId: commentId, finish: finish)
        }
    }

    /// The TV list rows carry no buttons; the comment's own detail page does.
    func lookUpDetailTokens(
        renderer: [String: Any],
        commentId: String,
        finish: @escaping (CommentActionTokens?) -> Void
    ) {
        let endpoint = renderer["detailViewEndpoint"]
        guard let detail = Self.deepString("continuation", in: endpoint)
            ?? Self.deepString("token", in: endpoint)
        else {
            finish(nil)
            return
        }
        tvNext(continuation: detail) { json in
            let inner = json.flatMap { Self.commentRenderer(id: commentId, in: $0) }
            finish(inner.flatMap { Self.tokens(in: $0) })
        }
    }

    func tvNext(continuation: String, completion: @escaping ([String: Any]?) -> Void) {
        OAuthClient.shared.validToken { [weak self] result in
            guard let self, case .success(let token) = result else {
                completion(nil)
                return
            }
            var body = self.tvContext
            body[JSONKey.continuation] = continuation
            self.execute(
                urlString: "\(self.baseURL)\(InnertubeEndpoint.next)",
                body: body,
                headers: self.authHeaders(token: token),
                logTag: "commentTokens"
            ) { json -> [String: Any]? in
                json
            } completion: { completion(try? $0.get()) }
        }
    }

    func sendCommentWrite(
        path: String,
        fields: [String: Any],
        completion: @escaping (Result<[String: Any], Error>) -> Void
    ) {
        OAuthClient.shared.validToken { [weak self] result in
            guard let self else {
                return
            }
            guard case .success(let token) = result else {
                DispatchQueue.main.async { completion(.failure(APIError.invalidResponse)) }
                return
            }
            var body = self.tvContext
            fields.forEach { body[$0.key] = $0.value }
            self.execute(
                urlString: "\(self.baseURL)\(path)",
                body: body,
                headers: self.authHeaders(token: token),
                logTag: "commentWrite(\(path))"
            ) { json -> [String: Any]? in
                Self.isRefusal(json) ? nil : json
            } completion: { outcome in
                DispatchQueue.main.async { completion(outcome) }
            }
        }
    }
}
