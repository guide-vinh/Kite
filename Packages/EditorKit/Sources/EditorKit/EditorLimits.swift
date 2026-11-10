/// Named limits of the editor view (CLAUDE.md §4).
enum EditorLimits {
    /// Lines lexed past the last visible line, so short scrolls are already colored.
    static let highlightMarginLines = 100
    /// Lines sampled from the top of a document to detect tab vs space indentation.
    static let indentationSampleLines = 1000
    /// UTF-16 units the bracket matcher scans from the caret's bracket for its pair; a pair farther away is not
    /// highlighted, so a huge file stays fast.
    static let bracketScanLength = 20000
    /// UTF-16 units of one draw pass checked for spaces and tabs to mark (Show Whitespace); past it (e.g. a minified
    /// one-line file without soft wrap) the rest of the pass shows no marks.
    static let whitespaceMarkScanLength = 50000
}
