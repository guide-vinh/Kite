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
    /// Documents longer than this (UTF-16 units) have no fold regions, so finding them (tokenizing every line) stays
    /// bounded; a file opened read-only for its size (over 2 MB) mostly has none.
    static let foldScanMaxLength = 2_000_000
    /// Documents with more lines than this have no fold regions (see `foldScanMaxLength`).
    static let foldScanMaxLines = 50000
}
