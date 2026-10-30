/// Collects Find in Files matches up to a limit and records whether more existed. Pure.
public struct ContentMatchCollector: Sendable {
    public let limit: Int
    public private(set) var matches: [ContentSearchMatch] = []
    public private(set) var isTruncated = false

    public init(limit: Int) {
        self.limit = max(limit, 0)
    }

    /// Adds `match` while there is room. Returns `false` once the limit is exceeded (the match is dropped and
    /// `isTruncated` set): the caller stops searching.
    public mutating func append(_ match: ContentSearchMatch) -> Bool {
        guard matches.count < limit else {
            isTruncated = true
            return false
        }
        matches.append(match)
        return true
    }

    public var result: ContentSearchResult {
        ContentSearchResult(matches: matches, isTruncated: isTruncated)
    }
}
