/// Collects Find in Files matches up to a limit and records whether more existed. Pure.
public struct ContentMatchCollector: Sendable {
    public let limit: Int
    /// The searcher's per-file cap (`nil`: none). A file whose kept matches reach it is reported in `cappedFiles`.
    public let perFileLimit: Int?
    public private(set) var matches: [ContentSearchMatch] = []
    public private(set) var isTruncated = false
    public private(set) var cappedFiles: Set<String> = []
    private var currentPath: String?
    private var currentCount = 0

    public init(limit: Int, perFileLimit: Int? = nil) {
        self.limit = max(limit, 0)
        self.perFileLimit = perFileLimit
    }

    /// Adds `match` while there is room. Returns `false` once the limit is exceeded (the match is dropped and
    /// `isTruncated` set): the caller stops searching.
    public mutating func append(_ match: ContentSearchMatch) -> Bool {
        guard matches.count < limit else {
            isTruncated = true
            return false
        }
        matches.append(match)
        countPerFile(match.relativePath)
        return true
    }

    public var result: ContentSearchResult {
        ContentSearchResult(matches: matches, isTruncated: isTruncated, cappedFiles: cappedFiles)
    }

    /// Counts the kept lines of the current file; both searchers report a file's lines adjacently.
    private mutating func countPerFile(_ path: String) {
        if path != currentPath {
            currentPath = path
            currentCount = 0
        }
        currentCount += 1
        if let perFileLimit, currentCount >= perFileLimit {
            cappedFiles.insert(path)
        }
    }
}
