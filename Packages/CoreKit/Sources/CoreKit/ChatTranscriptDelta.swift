/// What changed in a session's chat items since the last delta. With `reset`, `inserted` is the whole list and
/// replaces what was shown; otherwise `inserted` items go after the last one, `updated` items replace the item with
/// the same id, and `removed` ids leave (an abandoned branch after a rewind).
public struct ChatTranscriptDelta: Sendable, Equatable {
    public var inserted: [ChatItem]
    public var updated: [ChatItem]
    public var removed: [ChatItem.ID]
    public var reset: Bool
    /// The session's title (`custom-title`, else `ai-title`), when it changed.
    public var title: String?
    /// Set when the file's bytes before this offset were not read (the file is bigger than the reader's cap, or only
    /// its tail has been read so far).
    public var truncatedBeforeOffset: Int?

    public init(
        inserted: [ChatItem] = [],
        updated: [ChatItem] = [],
        removed: [ChatItem.ID] = [],
        reset: Bool = false,
        title: String? = nil,
        truncatedBeforeOffset: Int? = nil
    ) {
        self.inserted = inserted
        self.updated = updated
        self.removed = removed
        self.reset = reset
        self.title = title
        self.truncatedBeforeOffset = truncatedBeforeOffset
    }

    /// True when applying it changes nothing.
    public var isEmpty: Bool {
        inserted.isEmpty && updated.isEmpty && removed.isEmpty && !reset && title == nil
    }
}
