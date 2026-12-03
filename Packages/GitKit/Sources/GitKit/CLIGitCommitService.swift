import CoreKit
import Foundation

/// `GitCommitting` backed by `git commit -F -`. The user's hooks run and their config applies; never `--no-verify`.
/// The commit's output is only carried in `.commitFailed(output:)` and is never logged.
public struct CLIGitCommitService: GitCommitting {
    static let diffSubcommand = "diff"
    /// `--quiet` implies `--exit-code`: exit 0 = nothing staged, exit 1 = staged changes.
    static let stagedChangesArguments = ["--cached", "--quiet"]
    static let stagedChangesExitCode: Int32 = 1
    static let commitSubcommand = "commit"
    /// Message from stdin.
    static let messageFromStandardInputArguments = ["-F", "-"]
    static let amendOption = "--amend"
    static let logSubcommand = "log"
    /// `-z` ends the record with a NUL; `GitLastCommitParser` reads the NUL-separated fields. The other options keep
    /// the user's config from changing the output (signature checks, colour, a log encoding).
    static let lastCommitArguments = [
        "-1", "-z", "--no-show-signature", "--no-color", "--encoding=UTF-8",
        "--format=\(GitLastCommitParser.format)", GitRefQueries.headRef, "--",
    ]
    static let identitySubcommand = "var"
    /// Each can fail alone: the environment may name a committer while the config names nobody.
    static let identityVariables = ["GIT_COMMITTER_IDENT", "GIT_AUTHOR_IDENT"]
    /// Located with `rev-parse --git-path`, not by joining `.git`: a linked worktree keeps it elsewhere.
    static let mergeMessageArguments = ["--git-path", "MERGE_MSG"]
    static let configSubcommand = "config"
    /// `core.commentChar` and `core.commentString` are aliases; git lists both lowercased, the last value wins.
    static let commentPrefixArguments = ["-z", "--get-regexp", "^core\\.comment(char|string)$"]
    /// `git config --get-regexp` found no key.
    static let configMissingExitCode: Int32 = 1

    private var commands: GitCommandRunner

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

    public func withoutRepositoryHooks() -> any GitCommitting {
        var copy = self
        copy.commands = commands.withoutRepositoryHooks()
        return copy
    }

    public func commit(message: String, amend: Bool, in repository: URL) async throws(GitError) -> GitCommitResult {
        guard !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw .emptyCommitMessage }
        let location = try await RepositoryProbe(commands: commands).locate(repository)
        let refs = GitRefQueries(commands: commands)
        if amend, try await refs.isHeadUnborn(in: location.root) {
            throw .noCommits
        }
        if !amend, location.operation != .merging, try await !hasStagedChanges(in: location.root) {
            throw .nothingToCommit
        }
        let result = try await commands.run(
            Self.commitSubcommand,
            arguments: Self.messageFromStandardInputArguments + (amend ? [Self.amendOption] : []),
            in: location.root, standardInput: Data(message.utf8), timeout: GitKitTiming.commitTimeout,
            readOnly: false, runsRepositoryHooks: true
        )
        guard result.succeeded else {
            throw .commitFailed(output: Self.output(of: result))
        }
        guard let oid = try await refs.objectName(of: GitRefQueries.headRef, in: location.root) else {
            throw .parseFailed(detail: "HEAD missing after commit")
        }
        return GitCommitResult(oid: oid)
    }

    public func lastCommit(in repository: URL) async throws(GitError) -> GitCommitSummary? {
        let location = try await RepositoryProbe(commands: commands).locate(repository)
        if try await GitRefQueries(commands: commands).isHeadUnborn(in: location.root) {
            return nil
        }
        let result = try await commands.run(
            Self.logSubcommand, arguments: Self.lastCommitArguments, in: location.root,
            timeout: GitKitTiming.refQueryTimeout
        )
        guard result.succeeded else {
            throw GitFailureClassifier.error(for: result)
        }
        return try GitLastCommitParser.parse(result.standardOutput)
    }

    public func isIdentityConfigured(in repository: URL) async throws(GitError) -> Bool {
        for variable in Self.identityVariables {
            let result = try await commands.run(
                Self.identitySubcommand, arguments: [variable], in: repository, timeout: GitKitTiming.refQueryTimeout
            )
            switch result.status {
            case .exited(0):
                continue
            case .exited(GitFailureClassifier.fatalExitCode):
                return false
            default:
                throw GitFailureClassifier.error(for: result)
            }
        }
        return true
    }

    public func pendingMergeMessage(in repository: URL) async throws(GitError) -> String? {
        let location = try await RepositoryProbe(commands: commands).locate(repository)
        let file = try await mergeMessageFile(in: location.root)
        guard let text = try Self.contents(of: file) else {
            return nil
        }
        let prefix = try await commentPrefix(in: location.root)
        return GitCommentStripper(commentPrefix: prefix).strip(text)
    }

    private func mergeMessageFile(in root: URL) async throws(GitError) -> URL {
        let result = try await commands.run(
            GitRefQueries.subcommand, arguments: Self.mergeMessageArguments, in: root,
            timeout: GitKitTiming.refQueryTimeout
        )
        guard result.succeeded else {
            throw GitFailureClassifier.error(for: result)
        }
        guard let path = String(bytes: result.standardOutput.dropLast(), encoding: .utf8), !path.isEmpty else {
            throw .unsupportedPath
        }
        return URL(filePath: path, directoryHint: .notDirectory, relativeTo: root)
    }

    /// `nil` when the file does not exist. Decoded lossily: the text is only offered to the user to edit.
    private static func contents(of file: URL) throws(GitError) -> String? {
        do {
            return try String(decoding: Data(contentsOf: file), as: UTF8.self)
        } catch CocoaError.fileReadNoSuchFile, CocoaError.fileNoSuchFile {
            return nil
        } catch {
            throw .parseFailed(detail: "MERGE_MSG unreadable")
        }
    }

    private func commentPrefix(in root: URL) async throws(GitError) -> String {
        let result = try await commands.run(
            Self.configSubcommand, arguments: Self.commentPrefixArguments, in: root,
            timeout: GitKitTiming.refQueryTimeout
        )
        switch result.status {
        case .exited(0):
            return GitCommentStripper.commentPrefix(configOutput: result.standardOutput)
        case .exited(Self.configMissingExitCode):
            return GitCommentStripper.defaultCommentPrefix
        default:
            throw GitFailureClassifier.error(for: result)
        }
    }

    private func hasStagedChanges(in root: URL) async throws(GitError) -> Bool {
        let result = try await commands.run(
            Self.diffSubcommand, arguments: Self.stagedChangesArguments, in: root, timeout: GitKitTiming.diffTimeout
        )
        switch result.status {
        case .exited(0):
            return false
        case .exited(Self.stagedChangesExitCode):
            return true
        default:
            throw GitFailureClassifier.error(for: result)
        }
    }

    /// stdout + stderr, capped at `GitKitLimits.commitOutputMaxBytes`, decoded lossily (display only).
    static func output(of result: ProcessResult) -> String {
        GitFailureClassifier.output(of: result, maxBytes: GitKitLimits.commitOutputMaxBytes)
    }
}
