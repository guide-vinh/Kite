import Foundation

/// What a `TerminalSearch` found (brief T12 A4).
public struct TerminalSearchResult: Sendable, Equatable {
    /// The matches in reading order (scrollback first, then the screen), non-overlapping.
    public let matches: [TerminalSearchMatch]
    /// True when there were more matches than the cap; `matches` then holds the first `cap`.
    public let isTruncated: Bool
    /// True when `shouldContinue` stopped the search; `matches` then holds only those found before it.
    public let isCancelled: Bool

    public init(matches: [TerminalSearchMatch], isTruncated: Bool, isCancelled: Bool = false) {
        self.matches = matches
        self.isTruncated = isTruncated
        self.isCancelled = isCancelled
    }

    /// No matches.
    public static let empty = TerminalSearchResult(matches: [], isTruncated: false)
}
