import CoreKit

/// Collects what one `ChatTranscriptBuilder.append` changed, then turns it into a `ChatTranscriptDelta`. An item
/// inserted and changed in the same batch is only inserted; one inserted and removed is neither.
struct ChatDeltaRecorder: Sendable {
    private var inserted: [ChatItem.ID] = []
    private var insertedSet: Set<ChatItem.ID> = []
    private var updated: [ChatItem.ID] = []
    private var updatedSet: Set<ChatItem.ID> = []
    private var removed: [ChatItem.ID] = []
    var titleChanged = false

    mutating func insert(_ id: ChatItem.ID) {
        inserted.append(id)
        insertedSet.insert(id)
    }

    mutating func update(_ id: ChatItem.ID) {
        guard !insertedSet.contains(id), updatedSet.insert(id).inserted else {
            return
        }
        updated.append(id)
    }

    mutating func remove(_ id: ChatItem.ID) {
        if insertedSet.remove(id) != nil {
            inserted.removeAll { $0 == id }
            return
        }
        if updatedSet.remove(id) != nil {
            updated.removeAll { $0 == id }
        }
        removed.append(id)
    }

    /// The delta, read from the builder's current items; the recorder starts over.
    mutating func finish(items: [ChatItem], positions: [ChatItem.ID: Int], title: String?) -> ChatTranscriptDelta {
        let lookup = { (id: ChatItem.ID) in positions[id].map { items[$0] } }
        let delta = ChatTranscriptDelta(
            inserted: inserted.compactMap(lookup),
            updated: updated.compactMap(lookup),
            removed: removed,
            title: titleChanged ? title : nil
        )
        self = ChatDeltaRecorder()
        return delta
    }
}
