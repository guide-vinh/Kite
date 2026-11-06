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
            readOnly: false
        )
        guard result.succeeded else {
            throw .commitFailed(output: Self.output(of: result))
        }
        guard let oid = try await refs.objectName(of: GitRefQueries.headRef, in: location.root) else {
            throw .parseFailed(detail: "HEAD missing after commit")
        }
        return GitCommitResult(oid: oid)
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
        let combined = (result.standardOutput + result.standardError).prefix(GitKitLimits.commitOutputMaxBytes)
        return String(decoding: combined, as: UTF8.self)
    }
}
