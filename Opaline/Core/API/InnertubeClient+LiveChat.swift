import Foundation

// MARK: - Live chat
//
// The chat of a live stream, read the way the web player reads it: the
// watch page's `liveChatRenderer` names the first continuation, and
// `live_chat/get_live_chat` answers with the newest messages plus the next
// continuation and how long to wait before asking again.
//
// A finished stream keeps its chat as a replay. The same renderer then says
// `isReplay`, and `live_chat/get_live_chat_replay` answers with the messages
// around a position in the video, each stamped with its own.

struct LiveChatMessage {
    /// What the author is to the channel; the highest one counts.
    enum Role: Int {
        case viewer = 0
        case member = 1
        case moderator = 2
        case owner = 3
    }

    let id: String
    let author: String
    let text: String
    /// "$5.00" on a Super Chat; nil on a plain message.
    let amount: String?
    var avatarURL: URL?
    var role = Role.viewer
    var isVerified = false
    /// The colours of a Super Chat or membership card, as YouTube sends
    /// them (0xAARRGGBB); nil on a plain message.
    var headerColor: Int?
    var bodyColor: Int?
    /// Replay only: where in the video the message was written, in seconds.
    var offset: Double?
    var authorChannelId: String?
    /// What the message's own menu is asked for with (deleting it).
    var menuParams: String?

    /// Drawn as a coloured card instead of a line of text.
    var isCard: Bool {
        amount != nil || bodyColor != nil
    }
}

struct LiveChatPage {
    let messages: [LiveChatMessage]
    let continuation: String?
    /// Server-chosen wait before the next poll, in seconds.
    let wait: Double
}

/// Where a video's chat starts, and which of the two kinds it is.
struct LiveChatStart {
    let continuation: String
    let isReplay: Bool
    /// The stream's channel, which a message is addressed with.
    var channelId: String?
}

/// What asking for a video's chat found: `start` is nil when the video has
/// none, which is an answer and not a failure.
struct LiveChatLookup {
    let start: LiveChatStart?
}

extension InnertubeEndpoint {
    static let liveChat = "/live_chat/get_live_chat"
    static let liveChatReplay = "/live_chat/get_live_chat_replay"
}

extension InnertubeClient {
    static let liveChatReader = InnertubeClient()

    private static var liveChatHeaders: [String: String] {
        [
            HTTPHeader.contentType: HTTPHeaderValue.contentTypeJSON,
            HTTPHeader.xYoutubeClientName: InnertubeContexts.webClientHeaderName,
            HTTPHeader.xYoutubeClientVersion: InnertubeContexts.webClientVersion
        ]
    }

    /// The first chat continuation from the WEB watch page; an answer
    /// without one when the video has no chat (never live, chat off, or no
    /// replay kept), and a failure when no answer could be read at all.
    func fetchLiveChatStart(
        videoId: String,
        completion: @escaping (Result<LiveChatLookup, Error>) -> Void
    ) {
        var body = webContext
        body["videoId"] = videoId
        execute(
            urlString: "\(baseURL)\(InnertubeEndpoint.next)",
            body: body,
            headers: Self.liveChatHeaders,
            logTag: "liveChatStart(\(videoId))"
        ) { json -> LiveChatLookup? in
            LiveChatLookup(start: Self.liveChatStart(in: json))
        } completion: { result in
            DispatchQueue.main.async { completion(result) }
        }
    }

    /// `replayOffset`: seconds into a finished stream, for its chat replay;
    /// nil reads the chat of a stream that is live now.
    func fetchLiveChat(
        continuation: String,
        replayOffset: Double?,
        completion: @escaping (Result<LiveChatPage, Error>) -> Void
    ) {
        var body = webContext
        body[JSONKey.continuation] = continuation
        var endpoint = InnertubeEndpoint.liveChat
        if let replayOffset {
            endpoint = InnertubeEndpoint.liveChatReplay
            let offsetMs = Int(max(0, replayOffset) * 1_000)
            body["currentPlayerState"] = ["playerOffsetMs": String(offsetMs)]
        }
        execute(
            urlString: "\(baseURL)\(endpoint)",
            body: body,
            headers: Self.liveChatHeaders,
            logTag: replayOffset == nil ? "liveChat" : "liveChatReplay"
        ) { json -> LiveChatPage? in
            Self.parseLiveChat(json)
        } completion: { result in
            DispatchQueue.main.async { completion(result) }
        }
    }
}
