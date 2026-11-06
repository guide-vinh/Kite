/// Named limits of the diff view (CLAUDE.md §4).
public enum DiffLimits {
    /// Lines of context kept around a conflict region (git's own default for a patch).
    public static let conflictContextLines = 3
    /// Lines longer than this (UTF-16) are shown without syntax colours or word emphasis: tokenizing a minified
    /// line costs more than it shows.
    static let maxAnalyzedLineLength = 10000
    /// Word emphasis gives up beyond this many word pairs to compare, and marks the changed middle as one span.
    static let maxEmphasisComparisons = 250_000
    /// A pair sharing less than this part of its text is two different lines, not an edit: no word emphasis.
    static let minEmphasisSimilarity = 0.25
    /// The columns a tab is counted as when estimating the scrollable width; the view widens if a row needs more.
    static let estimatedTabColumns = 8
    /// A tab, for counting in UTF-8.
    static let tabByte = UInt8(ascii: "\t")
    /// Rendered rows kept in the view's cache.
    static let renderedRowCacheSize = 600
    /// Rows moved by one ↑ / ↓.
    static let arrowKeyRows = 1
}
