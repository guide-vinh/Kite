/// One row of a diff column.
public struct DiffRow: Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        case context
        case added
        case removed
        /// A `@@ … @@` header.
        case hunk
        /// A blank row that keeps split pairs aligned.
        case filler
        /// A conflicted file's `<<<<<<<`, `|||||||`, `=======` or `>>>>>>>` line (`ConflictRowKinds`).
        case conflictMarker
        /// A line of our side of a conflict (between `<<<<<<<` and `=======`).
        case conflictOurs
        /// A line of their side of a conflict (between `=======` and `>>>>>>>`).
        case conflictTheirs
    }

    public let kind: Kind
    public let text: String
    public let oldNumber: Int?
    public let newNumber: Int?
    /// Syntax tokens of `text`.
    public let tokens: [SyntaxToken]
    /// Changed spans of `text` (UTF-16 offsets, sorted, not overlapping).
    public let emphasis: [Range<Int>]

    public init(
        kind: Kind,
        text: String = "",
        oldNumber: Int? = nil,
        newNumber: Int? = nil,
        tokens: [SyntaxToken] = [],
        emphasis: [Range<Int>] = []
    ) {
        self.kind = kind
        self.text = text
        self.oldNumber = oldNumber
        self.newNumber = newNumber
        self.tokens = tokens
        self.emphasis = emphasis
    }

    /// The same row as another kind.
    func with(kind: Kind) -> DiffRow {
        DiffRow(
            kind: kind, text: text, oldNumber: oldNumber, newNumber: newNumber, tokens: tokens, emphasis: emphasis
        )
    }
}
