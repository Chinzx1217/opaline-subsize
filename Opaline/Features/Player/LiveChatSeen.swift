import Foundation

/// The messages a chat has already shown, so that none is shown twice. It
/// keeps the newest few thousand: forgetting them all at once, as it used
/// to, let a page that was read again bring a whole burst back.
struct LiveChatSeen {
    private static let limit = 4_000
    private var ids = Set<String>()
    private var order: [String] = []

    /// False for a message that was noted before.
    mutating func note(_ id: String) -> Bool {
        guard ids.insert(id).inserted else {
            return false
        }
        order.append(id)
        if order.count > Self.limit {
            let old = order.prefix(Self.limit / 2)
            ids.subtract(old)
            order.removeFirst(old.count)
        }
        return true
    }

    mutating func removeAll() {
        ids = []
        order = []
    }
}
