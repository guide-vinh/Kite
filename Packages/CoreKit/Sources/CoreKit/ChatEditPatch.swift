/// The change an `Edit` tool call made, from Claude Code's `structuredPatch`, capped by a named line limit.
public struct ChatEditPatch: Sendable, Equatable {
    public let hunks: [ChatEditHunk]
    /// True when lines past the limit were dropped.
    public let isTruncated: Bool

    public init(hunks: [ChatEditHunk], isTruncated: Bool) {
        self.hunks = hunks
        self.isTruncated = isTruncated
    }
}
