/// Named limits of the editor view (CLAUDE.md §4).
enum EditorLimits {
    /// Lines lexed past the last visible line, so short scrolls are already colored.
    static let highlightMarginLines = 100
    /// Lines sampled from the top of a document to detect tab vs space indentation.
    static let indentationSampleLines = 1000
}
