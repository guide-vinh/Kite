import CoreKit

/// The changes to the Chat view's rows since a sequence number, for the list to apply in place (CHATVIEW, design §5):
/// rows appended at the end, rows whose content or height changed, or a reload. Keeps the last `capacity` changes; a
/// reader that fell further behind reloads. Pure.
struct ChatListJournal: Sendable {
    enum Change: Equatable, Sendable {
        /// Everything changed (a reset, removed rows): reload the list.
        case reload
        /// `count` rows were added after the last one.
        case append(count: Int)
        /// The row with this id changed (content, expansion, loaded details): redraw and measure it again.
        case update(ChatItem.ID)
    }

    let capacity: Int
    private(set) var sequence = 0
    private var entries: [(sequence: Int, change: Change)] = []

    init(capacity: Int) {
        self.capacity = capacity
    }

    mutating func record(_ change: Change) {
        sequence += 1
        entries.append((sequence, change))
        if entries.count > capacity {
            entries.removeFirst(entries.count - capacity)
        }
    }

    /// The changes after `seen`, oldest first; `[.reload]` when the journal no longer reaches back that far.
    func changes(since seen: Int) -> [Change] {
        guard seen < sequence else {
            return []
        }
        guard let first = entries.first, first.sequence <= seen + 1 else {
            return [.reload]
        }
        return entries.filter { $0.sequence > seen }.map(\.change)
    }
}
