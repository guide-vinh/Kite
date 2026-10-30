import CoreKit
import Foundation
import os

/// Find in Files in a git repository: ONE `git grep` over tracked and untracked files (ignored ones only with
/// `includeIgnored`), run from `root` so paths come relative to it.
///
/// Safety: `git grep` runs no repository-configured command — no `--textconv` (`--no-textconv` is explicit), no
/// pager (git pages only when stdout is a terminal; ours is a pipe — proven by `GitSearchHardeningTests`), and
/// `GitCommandRunner` disables `core.fsmonitor`. A regex is POSIX extended (`-E`); highlights are computed by
/// `LineMatchLocator` (ICU) and fall back to git's `--column` when ICU finds nothing. Hidden paths and globs are
/// filtered after the search. Logs only counts and durations.
public struct GitGrepContentSearcher: ContentSearching {
    static let subcommand = "grep"
    static let baseArguments = [
        "--null", "-n", "--column", "-I", "--no-color", "--no-textconv", "--no-full-name", "--untracked",
    ]
    static let maxCountOption = "--max-count"
    static let noExcludeStandard = "--no-exclude-standard"
    static let noMatchExitCode: Int32 = 1
    /// `git grep` prints one of these (English under `LC_ALL=C`) before a regex compile error, then exits 128: the
    /// pattern's origin (`-e option` in current git, `command line` in older versions) and the quoted pattern.
    static let invalidPatternMarkers = ["fatal: -e option, '", "fatal: command line, '"]

    private let commands: GitCommandRunner
    private let logger: Logger
    private let maxCountPerFile: Int

    public init(
        runner: any ProcessRunner,
        locator: any ExecutableLocating,
        environment: ShellEnvironment,
        loggerFactory: LoggerFactory,
        maxCountPerFile: Int = GitKitLimits.grepMaxCountPerFile
    ) {
        logger = loggerFactory.logger(for: .gitKit)
        commands = GitCommandRunner(runner: runner, locator: locator, environment: environment, logger: logger)
        self.maxCountPerFile = maxCountPerFile
    }

    public func search(
        _ query: ContentSearchQuery,
        in root: URL,
        limit: Int
    ) async throws(SearchError) -> ContentSearchResult {
        guard !query.pattern.isEmpty, limit > 0 else {
            return ContentSearchResult(matches: [], isTruncated: false)
        }
        let clock = ContinuousClock()
        let start = clock.now
        let records = try await run(query, in: root)
        guard !Task.isCancelled else { throw .cancelled }
        let result = Self.collect(records, query: query, limit: limit, perFileLimit: maxCountPerFile)
        let elapsed = start.duration(to: clock.now)
        logger.info("git grep: \(records.count) lines, \(result.matches.count) kept in \(elapsed, privacy: .public)")
        return result
    }

    static func arguments(for query: ContentSearchQuery, maxCountPerFile: Int) -> [String] {
        var arguments = baseArguments + [maxCountOption, String(maxCountPerFile)]
        if query.includeIgnored {
            arguments.append(noExcludeStandard)
        }
        arguments.append(query.isRegex ? "-E" : "-F")
        if !query.isCaseSensitive {
            arguments.append("-i")
        }
        if query.isWholeWord {
            arguments.append("-w")
        }
        return arguments + ["-e", query.pattern, "--"]
    }

    private func run(_ query: ContentSearchQuery, in root: URL) async throws(SearchError) -> [GitGrepRecord] {
        let result: ProcessResult
        do {
            result = try await commands.run(
                Self.subcommand, arguments: Self.arguments(for: query, maxCountPerFile: maxCountPerFile),
                in: root, timeout: GitKitTiming.grepTimeout
            )
        } catch .processFailed(.cancelled) {
            throw .cancelled
        } catch {
            throw .git(error)
        }
        switch result.status {
        case .exited(0):
            do {
                return try GitGrepOutputParser.records([UInt8](result.standardOutput))
            } catch {
                throw .git(error)
            }
        case .exited(Self.noMatchExitCode):
            return []
        default:
            throw Self.failure(result)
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

    /// Filters hidden paths and globs, converts to matches and applies the limit. git prints files in index order and
    /// all lines of a file together, so matches stay grouped by file. A file that reached `perFileLimit` lines
    /// (`--max-count`) is reported in `cappedFiles`.
    static func collect(
        _ records: [GitGrepRecord],
        query: ContentSearchQuery,
        limit: Int,
        perFileLimit: Int? = nil
    ) -> ContentSearchResult {
        // `try?`: ICU may reject a valid POSIX ERE; highlights then come from git's column (`match(_:locator:)`).
        let locator = try? LineMatchLocator(query)
        let globs = GlobFilter(includes: query.includeGlobs, excludes: query.excludeGlobs)
        var collector = ContentMatchCollector(limit: limit, perFileLimit: perFileLimit)
        for record in records {
            if !query.includeHidden, ProjectPathRules.isHidden(record.path) {
                continue
            }
            guard !ProjectPathRules.isInGitDirectory(record.path), globs.accepts(record.path) else { continue }
            guard collector.append(match(record, locator: locator)) else { break }
        }
        return collector.result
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
