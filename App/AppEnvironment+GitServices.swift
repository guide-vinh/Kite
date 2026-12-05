import CoreKit
import GitKit
import ProcessKit

/// The composition root's git wiring: the services each workspace builds once its shell environment is ready.
extension AppEnvironment {
    /// `nonisolated`: called from the `@Sendable` factory once the shell environment is ready.
    nonisolated static func gitServices(
        runner: FoundationProcessRunner,
        locator: PathExecutableLocator,
        environment: ShellEnvironment,
        loggerFactory: LoggerFactory,
        trust: any RepositoryTrustPrompting
    ) -> GitServices {
        GitServices(
            status: CLIGitService(
                runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory
            ),
            ignore: CLIIgnoreChecker(
                runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory
            ),
            contentSearch: GitGrepContentSearcher(
                runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory
            ),
            fileEnumerator: GitLsFilesEnumerator(
                runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory
            ),
            branches: CLIGitBranchService(
                runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory
            ),
            diff: CLIGitDiffService(
                runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory
            ),
            index: CLIGitIndexService(
                runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory
            ),
            commit: CLIGitCommitService(
                runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory
            ),
            snapshot: CLIGitSnapshotService(
                runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory
            ),
            worktrees: CLIGitWorktreeService(
                runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory
            ),
            hunks: CLIGitHunkService(
                runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory
            ),
            trust: RepositoryTrustGate(
                inspector: CLIRepositoryCodeInspector(
                    runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory
                ),
                prompter: trust
            )
        )
    }
}
