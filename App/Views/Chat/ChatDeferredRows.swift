import CoreGraphics
import CoreKit

/// Rows of the Chat list whose height is not measured yet (CHATVIEW, design §7 append budget): an append that scrolls
/// past them measures only the rows that end up in view at once; these are drawn at an estimate (the mean of the rows
/// measured so far) until `ChatListController` measures them a few at a time on later turns of the main run loop.
/// Oldest first. Pure.
struct ChatDeferredRows {
    private(set) var ids: [ChatItem.ID] = []
    private var members: Set<ChatItem.ID> = []
    private var measuredTotal: CGFloat = 0
    private var measuredCount = 0

    var isEmpty: Bool {
        ids.isEmpty
    }

    /// The height a deferred row is drawn at: the mean measured height, or `Layout.chatRowEstimatedHeight` before any.
    var estimate: CGFloat {
        measuredCount == 0 ? Layout.chatRowEstimatedHeight : (measuredTotal / CGFloat(measuredCount)).rounded()
    }

    func contains(_ id: ChatItem.ID) -> Bool {
        members.contains(id)
    }

    mutating func insert(_ id: ChatItem.ID) {
        if members.insert(id).inserted {
            ids.append(id)
        }
    }

    /// The oldest deferred row, removed.
    mutating func popFirst() -> ChatItem.ID? {
        guard !ids.isEmpty else {
            return nil
        }
        let id = ids.removeFirst()
        members.remove(id)
        return id
    }

    /// A row was measured: the estimate follows the real heights.
    mutating func noteMeasured(_ height: CGFloat) {
        measuredTotal += height
        measuredCount += 1
    }

    mutating func removeAll() {
        ids.removeAll()
        members.removeAll()
    }
}
