import CoreKit
import Foundation

/// `GitHunkApplying` backed by `git apply` with a one-hunk patch on stdin (`HunkPatchBuilder`).
///
/// Every action: refuse what cannot be split (before git runs), refuse a conflicted path (`git ls-files --stage`),
/// `git apply --check`, then `git apply`. Exit 1 of either `git apply` (the patch does not apply) → `.hunkStale`.
/// `git apply` runs no hook; it still gets GitKit's default `core.hooksPath=/dev/null` and `core.fsmonitor=false`.
/// The repository's `apply.whitespace` and `apply.ignoreWhitespace` are overridden, so a hunk is applied byte for
/// byte and only where its context matches exactly (git may still find it at a shifted line, as `git add -p` does).
public struct CLIGitHunkService: GitHunkApplying {
    static let subcommand = "apply"
    static let checkOption = "--check"
    static let cachedOption = "--cached"
    static let reverseOption = "-R"
    /// Added lines are written as they are, never "fixed", whatever `apply.whitespace` says.
    static let exactOptions = ["--whitespace=nowarn", "--no-ignore-whitespace"]
    static let fromStandardInput = "-"
    /// `git apply` exits 1 when the patch does not apply (128 is a fatal error, e.g. a corrupt patch).
    static let doesNotApplyExitCode: Int32 = 1
    static let lsFilesSubcommand = "ls-files"
    static let stageArguments = ["--stage", "-z", "--"]

    private let commands: GitCommandRunner

    public init(
        runner: any ProcessRunner,
        locator: any ExecutableLocating,
        environment: ShellEnvironment,
        loggerFactory: LoggerFactory
    ) {
        commands = GitCommandRunner(
            runner: runner, locator: locator, environment: environment,
            logger: loggerFactory.logger(for: .gitKit)
        )
    }

    public func stageHunk(_ selection: GitHunkSelection, in repository: URL) async throws(GitError) {
        try await apply(selection, sides: [.unstaged, .untracked], direction: .forward, toIndex: true, in: repository)
    }

    public func unstageHunk(_ selection: GitHunkSelection, in repository: URL) async throws(GitError) {
        try await apply(selection, sides: [.staged], direction: .reverse, toIndex: true, in: repository)
    }

    public func discardHunkDestructively(_ selection: GitHunkSelection, in repository: URL) async throws(GitError) {
        // An intent-to-add file's diff is one "new file" hunk: applied in reverse it deletes the file outright.
        if selection.request.source == .unstaged, selection.file.change == .added {
            throw .hunkUnsupported(.newFile)
        }
        try await apply(selection, sides: [.unstaged], direction: .reverse, toIndex: false, in: repository)
    }

    /// The `git apply` options (after the subcommand) of one action; `check` adds `--check`.
    static func arguments(direction: HunkPatchBuilder.Direction, toIndex: Bool, check: Bool) -> [String] {
        var arguments = check ? [checkOption] : []
        if toIndex {
            arguments.append(cachedOption)
        }
        if direction == .reverse {
            arguments.append(reverseOption)
        }
        return arguments + exactOptions + [fromStandardInput]
    }

    private func apply(
        _ selection: GitHunkSelection,
        sides: [GitDiffSource],
        direction: HunkPatchBuilder.Direction,
        toIndex: Bool,
        in repository: URL
    ) async throws(GitError) {
        guard sides.contains(selection.request.source) else { throw .hunkUnsupported(.wrongSide) }
        let patch = try HunkPatchBuilder.patch(selection, direction: direction)
        let path = try GitPathspecs.commandLineArgument(selection.request.path)
        let root = try await RepositoryProbe(commands: commands).locate(repository).root
        switch try await indexEntryKind(path, in: root) {
        case .conflicted: throw .hunkConflicted
        case .submodule: throw .hunkUnsupported(.submodule)
        case .ordinary: break
        }
        for check in [true, false] {
            try await run(
                Self.arguments(direction: direction, toIndex: toIndex, check: check), patch: patch, check: check,
                in: root
            )
        }
    }

    private func run(_ arguments: [String], patch: Data, check: Bool, in root: URL) async throws(GitError) {
        let result = try await commands.run(
            Self.subcommand, arguments: arguments, in: root, standardInput: patch,
            timeout: GitKitTiming.applyTimeout, readOnly: check
        )
        if result.status == .exited(Self.doesNotApplyExitCode) {
            throw .hunkStale
        }
        guard result.succeeded else { throw GitFailureClassifier.error(for: result) }
    }

    private func indexEntryKind(_ path: String, in root: URL) async throws(GitError) -> IndexEntryKind {
        let result = try await commands.run(
            Self.lsFilesSubcommand, arguments: Self.stageArguments + [path], in: root,
            timeout: GitKitTiming.unmergedQueryTimeout, literalPathspecs: true
        )
        guard result.succeeded else { throw GitFailureClassifier.error(for: result) }
        return try IndexEntryKind.parse([UInt8](result.standardOutput))
    }
}
