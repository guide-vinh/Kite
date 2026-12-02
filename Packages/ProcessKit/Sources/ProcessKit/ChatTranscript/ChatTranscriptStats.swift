/// Line counts of a transcript read, for the log (never content).
struct ChatTranscriptStats: Sendable, Equatable {
    /// Lines decoded as JSON.
    var decoded = 0
    /// Bookkeeping lines skipped without decoding.
    var skipped = 0
    /// Lines that are not a transcript record or did not decode.
    var malformed = 0
    /// Lines of an unknown type.
    var unknown = 0
    /// Lines hidden by design (`isMeta`, `isSidechain`, duplicates).
    var hidden = 0
    /// Tool results whose tool call is not in the items (before the read start).
    var orphanResults = 0
}
