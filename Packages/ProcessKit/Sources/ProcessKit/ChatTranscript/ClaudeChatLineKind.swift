/// What the builder does with a transcript line, from its top-level `type` alone (design §1 record types).
enum ClaudeChatLineKind: Equatable {
    /// `user`, `assistant`, `system` and the title records: decoded.
    case decoded
    /// Bookkeeping (`api-request*`, `attachment`, `file-history*`, `last-prompt`, `queue-operation`, …): never
    /// decoded.
    case skipped
    /// A type this version does not know: shown as an unsupported row, not decoded.
    case unknown(String)
    /// No top-level type: not a transcript record.
    case malformed

    static let decodedTypes: Set = ["user", "assistant", "system", "ai-title", "custom-title", "summary"]
    static let skippedTypes: Set = [
        "attachment", "last-prompt", "queue-operation", "session-owner", "cost-state", "tools-used", "bridge-session",
        "atis-latch", "derived-from", "mode", "permission-mode", "agent-name", "progress",
    ]
    static let skippedPrefixes = ["api-request", "file-history", "data-flow"]

    init(type: String?) {
        guard let type else {
            self = .malformed
            return
        }
        if Self.decodedTypes.contains(type) {
            self = .decoded
        } else if Self.skippedTypes.contains(type) || Self.skippedPrefixes.contains(where: type.hasPrefix) {
            self = .skipped
        } else {
            self = .unknown(type)
        }
    }
}
