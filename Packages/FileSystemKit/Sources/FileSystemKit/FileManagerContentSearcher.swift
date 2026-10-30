import CoreKit
import Foundation
import os

/// Find in Files for a folder that is not a git repository: walks it with `FileManager` off the caller's actor.
///
/// The pattern is an ICU regular expression (`LineMatchLocator`); `includeIgnored` has no effect (nothing is ignored
/// outside a repository). Files are visited in walk order, so matches come grouped by file. Cancellation is checked
/// before every file and folder. Logs only counts and durations.
///
/// Secrets are never read (NFR-SEC-03): a file whose path matches `ProjectPathRules.isSensitive` (`.env*`, anything in
/// a `.ssh` folder, keychains) is skipped before it is opened, with hidden files on too, and a root that itself lies in
/// such a folder finds nothing. Hidden files are walked only with `includeHidden`.
public struct FileManagerContentSearcher: ContentSearching {
    private let logger: Logger
    private let maxFileBytes: Int
    private let maxMatchesPerFile: Int

    public init(
        loggerFactory: LoggerFactory,
        maxFileBytes: Int = FileSystemLimits.contentSearchMaxFileBytes,
        maxMatchesPerFile: Int = FileSystemLimits.contentSearchMaxMatchesPerFile
    ) {
        logger = loggerFactory.logger(for: .fileSystemKit)
        self.maxFileBytes = maxFileBytes
        self.maxMatchesPerFile = maxMatchesPerFile
    }

    @concurrent
    public func search(
        _ query: ContentSearchQuery,
        in root: URL,
        limit: Int
    ) async throws(SearchError) -> ContentSearchResult {
        guard !query.pattern.isEmpty, limit > 0, !ProjectPathRules.isSensitive(root.standardizedFileURL.path) else {
            return ContentSearchResult(matches: [], isTruncated: false)
        }
        let clock = ContinuousClock()
        let start = clock.now
        let scanner = try TextLineScanner(
            locator: LineMatchLocator(query), maxFileBytes: maxFileBytes, maxMatchesPerFile: maxMatchesPerFile
        )
        let globs = GlobFilter(includes: query.includeGlobs, excludes: query.excludeGlobs)
        var collector = ContentMatchCollector(limit: limit, perFileLimit: maxMatchesPerFile)
        var walker = ProjectTreeWalker(includeHidden: query.includeHidden)
        try walker.walk(root, relativePath: "") { item throws(SearchError) in
            guard !item.isDirectory, !item.isSymbolicLink, !ProjectPathRules.isSensitive(item.relativePath),
                  globs.accepts(item.relativePath)
            else { return true }
            guard !Task.isCancelled else { throw .cancelled }
            for match in scanner.matches(in: item.url, relativePath: item.relativePath) {
                guard collector.append(match) else { return false }
            }
            return true
        }
        let elapsed = start.duration(to: clock.now)
        logger.info("Folder search: \(collector.matches.count) matches in \(elapsed, privacy: .public)")
        return collector.result
    }
}
