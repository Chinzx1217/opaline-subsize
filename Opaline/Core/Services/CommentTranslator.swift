import Foundation

/// Machine translation of comments through Google's public web endpoint,
/// into the language chosen in Settings → Language (the same language the
/// auto-translated subtitles use).
enum CommentTranslator {
    private static let languageKey = "translation_language"
    private static var cache: [String: String] = [:]

    static var language: String {
        get {
            UserDefaults.standard.string(forKey: languageKey)
                ?? AppLanguage.effective.rawValue
        }
        set { UserDefaults.standard.set(newValue, forKey: languageKey) }
    }

    private static var googleCode: String {
        switch language {
        case "zh-Hans":
            return "zh-CN"
        case "zh-Hant":
            return "zh-TW"
        default:
            return language
        }
    }

    static func cached(_ id: String) -> String? {
        cache[id]
    }

    static func forget(_ id: String) {
        cache[id] = nil
    }

    /// Calls back on the main queue; the result is also kept for `cached`.
    static func translate(id: String, text: String, completion: @escaping (String?) -> Void) {
        var comps = URLComponents(string: "https://translate.googleapis.com/translate_a/single")
        comps?.queryItems = [
            URLQueryItem(name: "client", value: "gtx"),
            URLQueryItem(name: "sl", value: "auto"),
            URLQueryItem(name: "tl", value: googleCode),
            URLQueryItem(name: "dt", value: "t"),
            URLQueryItem(name: "q", value: text)
        ]
        guard let url = comps?.url else {
            completion(nil)
            return
        }
        let task = URLSession.shared.dataTask(with: url) { data, _, _ in
            let result = data.flatMap { parse($0) }
            DispatchQueue.main.async {
                if let result {
                    cache[id] = result
                }
                completion(result)
            }
        }
        task.resume()
    }

    private static func parse(_ data: Data) -> String? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [Any],
              let parts = root.first as? [[Any]]
        else {
            return nil
        }
        let text = parts.compactMap { $0.first as? String }.joined()
        return text.isEmpty ? nil : text
    }
}
