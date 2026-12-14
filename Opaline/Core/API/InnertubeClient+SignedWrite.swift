import Foundation

// MARK: - Signed-in writes that say what happened
//
// The chat's writes (send, delete) and deleting a comment go through here
// rather than through `execute`: that one turns every refused request into
// the same bare error, and nobody can tell a wrong argument from a client
// YouTube will not take the account's token from. Here a request can be
// tried as more than one client, each answer is kept — the HTTP status and
// YouTube's own status and message — and written to the debug log
// (Settings → share debug log). The token and cookies never are.
//
// Seen without an account (2026-12): `live_chat/send_message` validates its
// params before the sign-in for every client (400 for bad ones, 401 for
// good ones), so the params built here are the ones it expects;
// `live_chat/get_item_context_menu` answers the WEB client and refuses
// TVHTML5 outright (400 FAILED_PRECONDITION).

/// A client a signed-in write can go out as, with the account's bearer.
enum SignedClient: String {
    case tv = "TVHTML5"
    case web = "WEB"
    case android = "ANDROID"
}

/// One request of a write: the client it goes out as and its own fields.
struct SignedStep {
    let client: SignedClient
    let fields: [String: Any]
}

/// How one request was answered when it was not accepted.
struct SignedAttempt {
    let client: SignedClient
    /// The HTTP status; 0 when there was no answer at all.
    let status: Int
    /// YouTube's status and message ("INVALID_ARGUMENT Request contains…").
    let detail: String

    var line: String {
        "\(client.rawValue) \(status) \(detail)".trimmingCharacters(in: .whitespaces)
    }
}

/// Every request of a write was refused, or one got no answer.
struct SignedFailure: Error {
    let attempts: [SignedAttempt]

    /// What to show: one line per request, short enough to read back.
    var summary: String {
        attempts.map(\.line).joined(separator: "\n")
    }

    init(_ attempts: [SignedAttempt]) {
        self.attempts = attempts
    }

    /// A failure that is not YouTube's answer (nothing to send with).
    init(reason: String) {
        attempts = [SignedAttempt(client: .tv, status: 0, detail: reason)]
    }
}

extension InnertubeClient {
    private static let signedTransport: HTTPTransport = URLSessionTransport()
    private static let detailLimit = 140

    private static func context(for client: SignedClient) -> [String: Any] {
        switch client {
        case .tv:
            return InnertubeContexts.tv
        case .web:
            return InnertubeContexts.web
        case .android:
            return InnertubeContexts.android
        }
    }

    private static func headers(for client: SignedClient, token: String) -> [String: String] {
        var headers = [
            HTTPHeader.contentType: HTTPHeaderValue.contentTypeJSON,
            HTTPHeader.authorization: "Bearer \(token)"
        ]
        switch client {
        case .tv:
            break
        case .web:
            headers[HTTPHeader.xYoutubeClientName] = InnertubeContexts.webClientHeaderName
            headers[HTTPHeader.userAgent] = UserAgent.chromeDesktop
        case .android:
            headers[HTTPHeader.userAgent] = UserAgent.androidPhone
        }
        return headers
    }

    /// YouTube's own words for a refused request, from its error body.
    static func errorDetail(in data: Data) -> String {
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        let error = json?["error"] as? [String: Any]
        let status = error?["status"] as? String ?? ""
        let message = error?["message"] as? String ?? ""
        var detail = "\(status) \(message)".trimmingCharacters(in: .whitespaces)
        if detail.isEmpty {
            detail = String(data: data.prefix(detailLimit), encoding: .utf8) ?? ""
        }
        return String(detail.replacingOccurrences(of: "\n", with: " ").prefix(detailLimit))
    }

    private static func attempt(
        from result: Result<HTTPResponse, Error>,
        client: SignedClient
    ) -> SignedAttempt {
        switch result {
        case .failure(let error):
            let text = "no answer: \(error.localizedDescription)"
            return SignedAttempt(client: client, status: 0, detail: text)
        case .success(let response):
            let isAccepted = response.status / 100 == 2
            let detail = isAccepted ? "OK" : errorDetail(in: response.data)
            return SignedAttempt(client: client, status: response.status, detail: detail)
        }
    }

    private static func request(for step: SignedStep, url: URL, token: String) -> HTTPRequest {
        var body = context(for: step.client)
        step.fields.forEach { body[$0.key] = $0.value }
        return HTTPRequest(
            method: .post,
            url: url,
            headers: headers(for: step.client, token: token),
            body: try? JSONSerialization.data(withJSONObject: body),
            sendsCookies: false
        )
    }

    /// Sends the steps one after another until one is answered with a 2xx,
    /// whose JSON is handed back (it can still say no in its own words: the
    /// caller reads it). A refused step leads on to the next; a step that
    /// got no answer ends it there, since it may have arrived. Calls back
    /// on the main queue.
    func signedPost(
        path: String,
        steps: [SignedStep],
        tag: String,
        completion: @escaping (Result<[String: Any], SignedFailure>) -> Void
    ) {
        OAuthClient.shared.validToken { [weak self] result in
            guard let self, case .success(let token) = result else {
                AppLog.innertube("\(tag): no valid token")
                let failure = SignedFailure(reason: "no valid sign-in token")
                DispatchQueue.main.async { completion(.failure(failure)) }
                return
            }
            let run = SignedRun(path: path, steps: steps, tag: tag, token: token)
            self.signedSend(run, index: 0, failed: []) { outcome in
                DispatchQueue.main.async { completion(outcome) }
            }
        }
    }

    private func signedSend(
        _ run: SignedRun,
        index: Int,
        failed: [SignedAttempt],
        completion: @escaping (Result<[String: Any], SignedFailure>) -> Void
    ) {
        guard index < run.steps.count, let url = URL(string: "\(baseURL)\(run.path)") else {
            completion(.failure(SignedFailure(failed)))
            return
        }
        let step = run.steps[index]
        let request = Self.request(for: step, url: url, token: run.token)
        Self.signedTransport.send(request, cancellationToken: nil) { [weak self] result in
            let attempt = Self.attempt(from: result, client: step.client)
            let number = "\(index + 1)/\(run.steps.count)"
            AppLog.innertube("\(run.tag) \(number): \(attempt.line)")
            if let response = try? result.get(), attempt.status / 100 == 2 {
                let parsed = try? JSONSerialization.jsonObject(with: response.data)
                completion(.success(parsed as? [String: Any] ?? [:]))
                return
            }
            guard let self, attempt.status != 0 else {
                completion(.failure(SignedFailure(failed + [attempt])))
                return
            }
            let refused = failed + [attempt]
            self.signedSend(run, index: index + 1, failed: refused, completion: completion)
        }
    }
}

/// What stays the same through the steps of one write.
private struct SignedRun {
    let path: String
    let steps: [SignedStep]
    let tag: String
    let token: String
}
