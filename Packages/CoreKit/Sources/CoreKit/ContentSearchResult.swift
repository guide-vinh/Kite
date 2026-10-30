/// The matches of one Find in Files search.
public struct ContentSearchResult: Sendable, Equatable {
    /// Grouped by file (all matches of a file are adjacent), lines ascending within a file.
    public let matches: [ContentSearchMatch]
    /// More matches exist than `matches` holds (the caller's limit was reached).
    public let isTruncated: Bool
    /// Relative paths of the files whose matching lines reached the searcher's per-file cap (`git grep --max-count`
    /// or the walker's per-file limit): later matching lines of those files may exist but were not reported. A file
    /// with exactly the cap's number of matching lines is included too (the searchers cannot tell the difference).
    public let cappedFiles: Set<String>

    public init(matches: [ContentSearchMatch], isTruncated: Bool, cappedFiles: Set<String> = []) {
        self.matches = matches
        self.isTruncated = isTruncated
        self.cappedFiles = cappedFiles
    }
}
