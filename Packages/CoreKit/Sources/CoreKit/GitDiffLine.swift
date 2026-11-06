/// One line of a hunk.
public struct GitDiffLine: Sendable, Equatable {
    public var kind: GitDiffLineKind
    /// Without the prefix character and line terminator; lossy UTF-8 (display only).
    public var text: String
    /// `nil` for additions.
    public var oldLineNumber: Int?
    /// `nil` for deletions.
    public var newLineNumber: Int?
    /// The line ended in `\r\n` (CRLF file); the `\r` is not part of `text`.
    public var hasCarriageReturn: Bool
    /// Followed by the `\ No newline at end of file` marker.
    public var isMissingFinalNewline: Bool

    public init(
        kind: GitDiffLineKind,
        text: String,
        oldLineNumber: Int?,
        newLineNumber: Int?,
        hasCarriageReturn: Bool = false,
        isMissingFinalNewline: Bool = false
    ) {
        self.kind = kind
        self.text = text
        self.oldLineNumber = oldLineNumber
        self.newLineNumber = newLineNumber
        self.hasCarriageReturn = hasCarriageReturn
        self.isMissingFinalNewline = isMissingFinalNewline
    }
}
