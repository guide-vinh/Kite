import CoreKit
import Foundation

/// Applying the reader's deltas to the list (CHATVIEW): a reset replaces it, removed ids leave (a rewind), updated
/// items replace theirs in place, inserted items go after the last one. Each change is recorded in `journal` for the
/// list; inserts while the user reads above the bottom raise the "New messages" pill.
extension ChatViewModel {
    func apply(_ delta: ChatTranscriptDelta) {
        if delta.reset {
            resetsSeen += 1
            replaceItems(delta.inserted)
            history = Self.history(after: delta, resetsSeen: resetsSeen)
        } else {
            if !delta.removed.isEmpty {
                let gone = Set(delta.removed)
                replaceItems(items.filter { !gone.contains($0.id) })
            }
            for item in delta.updated {
                replace(item)
            }
            append(delta.inserted)
        }
        if let title = delta.title {
            self.title = title
        }
        resolveLinks(in: delta.reset ? items : delta.inserted + delta.updated)
    }

    /// Replaces the whole list (a reset, a removal, close): drops what belonged to items that are gone.
    func replaceItems(_ newItems: [ChatItem]) {
        items = newItems
        indexByID = Dictionary(newItems.enumerated().map { ($1.id, $0) }) { first, _ in first }
        let ids = Set(indexByID.keys)
        expanded = expanded.filter(ids.contains)
        details = details.filter { ids.contains($0.key) }
        linkedTexts = linkedTexts.filter { ids.contains($0.key) }
        toolLinks = toolLinks.filter { ids.contains($0.key) }
        revisions = revisions.filter { ids.contains($0.key) }
        markdownCache = markdownCache.filter { ids.contains($0.key) }
        hasNewMessages = false
        record(.reload)
    }

    /// The revision of a row: grows each time its content or height may have changed (the list's height cache key).
    func revision(of id: ChatItem.ID) -> Int {
        revisions[id] ?? 0
    }

    /// Marks a row changed for the list.
    func bump(_ id: ChatItem.ID) {
        revisions[id, default: 0] += 1
        record(.update(id))
    }

    func record(_ change: ChatListJournal.Change) {
        journal.record(change)
        listSequence = journal.sequence
    }

    private func replace(_ item: ChatItem) {
        guard let index = indexByID[item.id] else {
            return
        }
        items[index] = item
        markdownCache[item.id] = nil
        bump(item.id)
    }

    private func append(_ newItems: [ChatItem]) {
        let fresh = newItems.filter { indexByID[$0.id] == nil }
        guard !fresh.isEmpty else {
            return
        }
        for item in fresh {
            indexByID[item.id] = items.count
            items.append(item)
        }
        record(.append(count: fresh.count))
        if !isAtBottom {
            hasNewMessages = true
        }
    }

    /// The first reset of a stream carries a truncation while the rest of the file is read (`loadingEarlier`); a
    /// later one carries it only when the file is over the reader's cap (`truncated`).
    private static func history(after delta: ChatTranscriptDelta, resetsSeen: Int) -> ChatHistoryNotice? {
        guard delta.truncatedBeforeOffset != nil else {
            return nil
        }
        return resetsSeen > 1 ? .truncated : .loadingEarlier
    }
}
