/// The matches of one Find in Files search.
public struct ContentSearchResult: Sendable, Equatable {
    /// Grouped by file (all matches of a file are adjacent), lines ascending within a file.
    public let matches: [ContentSearchMatch]
    /// More matches exist than `matches` holds (the caller's limit was reached).
    public let isTruncated: Bool

    public init(matches: [ContentSearchMatch], isTruncated: Bool) {
        self.matches = matches
        self.isTruncated = isTruncated
    }
}
