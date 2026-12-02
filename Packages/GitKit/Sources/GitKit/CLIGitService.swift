import CoreKit
import Foundation

/// `GitService` backed by the git CLI (`rev-parse` + `status --porcelain=v2 -z`).
public struct CLIGitService: GitService {
    static let statusSubcommand = "status"
    static let statusArguments = ["--porcelain=v2", "-z", "--branch", "--untracked-files=all"]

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

    public func status(at folder: URL) async throws(GitError) -> GitRepositoryStatus {
        let location = try await RepositoryProbe(commands: commands).locate(folder)
        let filterOverrides = try await RepositoryFilterGuard(commands: commands).environment(for: location.root)
        let result = try await commands.run(
            Self.statusSubcommand, arguments: Self.statusArguments,
            in: location.root, timeout: GitKitTiming.statusTimeout, extraEnvironment: filterOverrides
        )
        guard result.succeeded else {
            throw GitFailureClassifier.error(for: result)
        }
        let status = try GitStatusParser().parse(result.standardOutput)
        return GitRepositoryStatus(root: location.root, status: status, operation: location.operation)
    }
}
