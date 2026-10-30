import CoreKit
import Foundation
import os

/// Find in Files in a git repository: ONE `git grep` over tracked and untracked files (ignored ones only with
/// `includeIgnored`), run from `root` so paths come relative to it.
///
/// Safety: `git grep` runs no repository-configured command — no `--textconv` (`--no-textconv` is explicit), no
/// pager (git pages only when stdout is a terminal; ours is a pipe — proven by `GitSearchHardeningTests`), and
/// `GitCommandRunner` disables `core.fsmonitor`. Secrets are never opened: `GitGrepPathspecs` excludes the sensitive
/// paths of `ProjectPathRules` always and hidden paths unless `includeHidden`, so git does not read them
/// (NFR-SEC-03); a root that itself lies in such a folder finds nothing.
///
/// The pattern and highlight follow `GitGrepPattern` (Unicode case-insensitive literals are rewritten). Highlights
/// are computed by `LineMatchLocator` (ICU) and fall back to git's `--column` when ICU finds nothing. Globs go to
/// git as pathspecs where git matches them exactly or as a superset (`GitGrepPathspecs.globs`), so files they reject
/// do not fill the output budget; `GlobFilter` still filters the records afterwards and decides the result.
/// stdout is bounded by `GitKitLimits.grepMaxOutputBytes`: on reaching it git is stopped, the incomplete last record
/// dropped and the result marked truncated. Logs only counts and durations.
public struct GitGrepContentSearcher: ContentSearching {
    static let subcommand = "grep"
    static let baseArguments = [
        "--null", "-n", "--column", "-I", "--no-color", "--no-textconv", "--no-full-name", "--untracked",
    ]
    static let maxCountOption = "--max-count"
    static let noExcludeStandard = "--no-exclude-standard"
    static let patternOption = "-e"
    static let endOfOptions = "--"
    static let noMatchExitCode: Int32 = 1
    /// `git grep` prints one of these (English under `LC_ALL=C`) before a regex compile error, then exits 128: the
    /// pattern's origin (`-e option` in current git, `command line` in older versions) and the quoted pattern.
    static let invalidPatternMarkers = ["fatal: -e option, '", "fatal: command line, '"]

    private let commands: GitCommandRunner
    private let logger: Logger
    private let maxCountPerFile: Int
    private let maxOutputBytes: Int

    public init(
        runner: any ProcessRunner,
        locator: any ExecutableLocating,
        environment: ShellEnvironment,
        loggerFactory: LoggerFactory,
        maxCountPerFile: Int = GitKitLimits.grepMaxCountPerFile,
        maxOutputBytes: Int = GitKitLimits.grepMaxOutputBytes
    ) {
        logger = loggerFactory.logger(for: .gitKit)
        commands = GitCommandRunner(runner: runner, locator: locator, environment: environment, logger: logger)
        self.maxCountPerFile = maxCountPerFile
        self.maxOutputBytes = maxOutputBytes
    }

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
        let (records, isOutputTruncated) = try await run(query, in: root)
        guard !Task.isCancelled else { throw .cancelled }
        let result = Self.collect(
            records, query: query, limit: limit, perFileLimit: maxCountPerFile, isOutputTruncated: isOutputTruncated
        )
        let elapsed = start.duration(to: clock.now)
        logger.info("git grep: \(records.count) lines, \(result.matches.count) kept in \(elapsed, privacy: .public)")
        return result
    }

    static func arguments(for query: ContentSearchQuery, maxCountPerFile: Int) -> [String] {
        var arguments = baseArguments + [maxCountOption, String(maxCountPerFile)]
        if query.includeIgnored {
            arguments.append(noExcludeStandard)
        }
        let pattern = GitGrepPattern(query)
        return arguments + pattern.options + [patternOption, pattern.pattern, endOfOptions]
            + GitGrepPathspecs.excludes(includeHidden: query.includeHidden)
            + GitGrepPathspecs.globs(GlobFilter(includes: query.includeGlobs, excludes: query.excludeGlobs))
    }

    /// The parsed records and whether stdout was cut at `maxOutputBytes`.
    private func run(
        _ query: ContentSearchQuery,
        in root: URL
    ) async throws(SearchError) -> (records: [GitGrepRecord], isTruncated: Bool) {
        let result: ProcessResult
        do {
            result = try await commands.run(
                Self.subcommand, arguments: Self.arguments(for: query, maxCountPerFile: maxCountPerFile),
                in: root, timeout: GitKitTiming.grepTimeout, outputLimit: maxOutputBytes
            )
        } catch .processFailed(.cancelled) {
            throw .cancelled
        } catch {
            throw .git(error)
        }
        // A cut run was stopped by Kite, so its exit status says nothing about the search.
        if result.isOutputTruncated {
            return try (Self.parse(result, isTruncated: true), true)
        }
        switch result.status {
        case .exited(0):
            return try (Self.parse(result, isTruncated: false), false)
        case .exited(Self.noMatchExitCode):
            return ([], false)
        default:
            throw Self.failure(result)
        }
    }

    private static func parse(_ result: ProcessResult, isTruncated: Bool) throws(SearchError) -> [GitGrepRecord] {
        do {
            return try GitGrepOutputParser.records([UInt8](result.standardOutput), isTruncated: isTruncated)
        } catch {
            throw .git(error)
        }
    }

    private static func failure(_ result: ProcessResult) -> SearchError {
        let standardError = String(decoding: result.standardError, as: UTF8.self)
        if result.status == .exited(GitFailureClassifier.fatalExitCode),
           invalidPatternMarkers.contains(where: standardError.contains)
        {
            return .invalidPattern
        }
        return .git(GitFailureClassifier.error(for: result))
    }

    /// Filters hidden and sensitive paths (git already excluded them; this keeps the rule even for a runner that did
    /// not) and globs, converts to matches and applies the limit. git prints files in index order and all lines of a
    /// file together, so matches stay grouped by file. A file that reached `perFileLimit` lines (`--max-count`) is
    /// reported in `cappedFiles`. `isOutputTruncated` marks the result truncated even below `limit`.
    static func collect(
        _ records: [GitGrepRecord],
        query: ContentSearchQuery,
        limit: Int,
        perFileLimit: Int? = nil,
        isOutputTruncated: Bool = false
    ) -> ContentSearchResult {
        let pattern = GitGrepPattern(query)
        // `try?`: ICU may reject a valid POSIX ERE; highlights then come from git's column (`match(_:locator:)`).
        let locator = try? LineMatchLocator(pattern.locatorQuery)
        let globs = GlobFilter(includes: query.includeGlobs, excludes: query.excludeGlobs)
        var collector = ContentMatchCollector(limit: limit, perFileLimit: perFileLimit)
        for record in records where isSearchable(record.path, query: query) && globs.accepts(record.path) {
            if pattern.requiresLocatorMatch, locator?.ranges(in: record.text).isEmpty ?? true {
                continue
            }
            guard collector.append(match(record, locator: locator)) else { break }
        }
        let result = collector.result
        guard isOutputTruncated, !result.isTruncated else { return result }
        return ContentSearchResult(matches: result.matches, isTruncated: true, cappedFiles: result.cappedFiles)
    }

    private static func isSearchable(_ path: String, query: ContentSearchQuery) -> Bool {
        (query.includeHidden || !ProjectPathRules.isHidden(path)) && !ProjectPathRules.isSensitive(path)
            && !ProjectPathRules.isInGitDirectory(path)
    }

    static func match(_ record: GitGrepRecord, locator: LineMatchLocator?) -> ContentSearchMatch {
        var ranges = locator?.ranges(in: record.text) ?? []
        if ranges.isEmpty, let fallback = LineMatchLocator.fallbackRange(
            in: record.text,
            byteColumn: record.byteColumn
        ) {
            ranges = [fallback]
        }
        let column = (ranges.first?.lowerBound ?? 0) + 1
        return ContentSearchMatch(
            relativePath: record.path, line: record.line, column: column, lineText: record.text, matchRanges: ranges
        )
    }
}
