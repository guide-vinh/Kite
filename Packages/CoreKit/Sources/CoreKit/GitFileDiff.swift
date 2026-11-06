/// One file's parsed patch.
public struct GitFileDiff: Sendable, Equatable {
    public var change: GitDiffChange
    /// Rename/copy similarity percent; `nil` otherwise.
    public var similarity: Int?
    /// From `old mode` / `deleted file mode`.
    public var oldMode: String?
    /// From `new mode` / `new file mode`.
    public var newMode: String?
    public var isBinary: Bool
    public var hunks: [GitDiffHunk]

    public init(
        change: GitDiffChange,
        similarity: Int? = nil,
        oldMode: String? = nil,
        newMode: String? = nil,
        isBinary: Bool = false,
        hunks: [GitDiffHunk] = []
    ) {
        self.change = change
        self.similarity = similarity
        self.oldMode = oldMode
        self.newMode = newMode
        self.isBinary = isBinary
        self.hunks = hunks
    }
}
