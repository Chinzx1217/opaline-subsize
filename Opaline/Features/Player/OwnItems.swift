import Foundation

/// Which chat messages and comments are the signed-in account's own: the
/// ones it wrote from here (by id), and whatever carries the account's
/// channel id once an answer from YouTube has named it. Only those are
/// offered for deleting; YouTube has the last word either way.
enum OwnItems {
    private static let channelKey = "ownItems_channelId"
    private static let idsKey = "ownItems_ids"
    private static let maxIds = 300

    private(set) static var channelId: String? {
        get { UserDefaults.standard.string(forKey: channelKey) }
        set { UserDefaults.standard.set(newValue, forKey: channelKey) }
    }

    private static var ids: [String] {
        get { UserDefaults.standard.stringArray(forKey: idsKey) ?? [] }
        set { UserDefaults.standard.set(Array(newValue.suffix(maxIds)), forKey: idsKey) }
    }

    /// Something the account just wrote, as YouTube's answer describes it.
    static func note(id: String?, channelId: String?) {
        if let channelId, channelId.hasPrefix("UC") {
            self.channelId = channelId
        }
        if let id, !ids.contains(id) {
            ids.append(id)
        }
    }

    static func isMine(id: String, authorChannelId: String?) -> Bool {
        guard OAuthClient.shared.isSignedIn else {
            return false
        }
        if ids.contains(id) {
            return true
        }
        guard let mine = channelId, let authorChannelId else {
            return false
        }
        return mine == authorChannelId
    }

    /// Signed out: the next account owns none of this.
    static func forget() {
        UserDefaults.standard.removeObject(forKey: channelKey)
        UserDefaults.standard.removeObject(forKey: idsKey)
        LiveChatOptions.isSendRefused = false
    }
}
