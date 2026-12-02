import CoreKit
import Foundation
@testable import GitKit

/// Canned values for fake-runner tests. Paths point into a non-existent temp folder, so the probe's
/// MERGE_HEAD / rebase checks always find nothing.
enum FakeGit {
    static let executable = URL(fileURLWithPath: "/fake/bin/git")
    static let base = FileManager.default.temporaryDirectory
        .appendingPathComponent("GitKitFake-does-not-exist", isDirectory: true)
    static let root = base.appendingPathComponent("repo", isDirectory: true)
    static let subfolder = root.appendingPathComponent("sub", isDirectory: true)
    static let environment = ShellEnvironment(
        shell: nil, variables: ["PATH": "/fake/bin", "HOME": "/fake/home"], source: .loginShell
    )
    static let loggerFactory = LoggerFactory(subsystem: "GitKitTests")

    static func result(_ status: ProcessExitStatus, stdout: String = "", stderr: String = "") -> ProcessResult {
        ProcessResult(status: status, standardOutput: Data(stdout.utf8), standardError: Data(stderr.utf8))
    }

    /// What `git rev-parse` prints for `root` with no operation in progress.
    static var probeOutput: String {
        let gitDirectory = root.appendingPathComponent(".git").path
        return [root.path, "\(gitDirectory)/MERGE_HEAD", "\(gitDirectory)/rebase-merge", "\(gitDirectory)/rebase-apply"]
            .map { $0 + "\n" }
            .joined()
    }

    static var probeSuccess: Result<ProcessResult, ProcessError> {
        .success(result(.exited(0), stdout: probeOutput))
    }

    /// The outcomes of `RepositoryFilterGuard`'s two calls finding nothing: no filter key (`git config` exits 1) and
    /// no submodule (empty `git ls-files --stage`).
    static var noFilterOverrides: [Result<ProcessResult, ProcessError>] {
        [.success(result(.exited(1))), .success(result(.exited(0)))]
    }

    static func service(
        _ runner: FakeProcessRunner,
        locator: URL? = executable,
        environment: ShellEnvironment = environment
    ) -> CLIGitService {
        CLIGitService(
            runner: runner, locator: FakeExecutableLocator(location: locator),
            environment: environment, loggerFactory: loggerFactory
        )
    }

    static func branchService(_ runner: FakeProcessRunner) -> CLIGitBranchService {
        CLIGitBranchService(
            runner: runner, locator: FakeExecutableLocator(location: executable),
            environment: environment, loggerFactory: loggerFactory
        )
    }

    static func diffService(
        _ runner: FakeProcessRunner,
        maxOutputBytes: Int = GitKitLimits.diffMaxOutputBytes,
        maxLines: Int = GitKitLimits.diffMaxLines
    ) -> CLIGitDiffService {
        CLIGitDiffService(
            runner: runner, locator: FakeExecutableLocator(location: executable),
            environment: environment, loggerFactory: loggerFactory, maxOutputBytes: maxOutputBytes, maxLines: maxLines
        )
    }

    static func indexService(
        _ runner: FakeProcessRunner,
        cleanMaxPaths: Int = GitKitLimits.cleanMaxPathsPerBatch,
        cleanMaxBytes: Int = GitKitLimits.cleanMaxArgumentBytesPerBatch
    ) -> CLIGitIndexService {
        CLIGitIndexService(
            runner: runner, locator: FakeExecutableLocator(location: executable),
            environment: environment, loggerFactory: loggerFactory,
            cleanMaxPaths: cleanMaxPaths, cleanMaxBytes: cleanMaxBytes
        )
    }

    static func snapshotService(_ runner: FakeProcessRunner, temporaryBase: URL) -> CLIGitSnapshotService {
        CLIGitSnapshotService(
            runner: runner, locator: FakeExecutableLocator(location: executable),
            environment: environment, loggerFactory: loggerFactory, limits: .standard, temporaryBase: temporaryBase
        )
    }

    static func worktreeService(_ runner: FakeProcessRunner) -> CLIGitWorktreeService {
        CLIGitWorktreeService(
            runner: runner, locator: FakeExecutableLocator(location: executable),
            environment: environment, loggerFactory: loggerFactory
        )
    }

    static func commitService(_ runner: FakeProcessRunner) -> CLIGitCommitService {
        CLIGitCommitService(
            runner: runner, locator: FakeExecutableLocator(location: executable),
            environment: environment, loggerFactory: loggerFactory
        )
    }

    static func checker(
        _ runner: FakeProcessRunner,
        locator: URL? = executable,
        environment: ShellEnvironment = environment,
        maxPaths: Int = GitKitLimits.checkIgnoreMaxPathsPerBatch,
        maxBytes: Int = GitKitLimits.checkIgnoreMaxInputBytesPerBatch
    ) -> CLIIgnoreChecker {
        CLIIgnoreChecker(
            runner: runner, locator: FakeExecutableLocator(location: locator),
            environment: environment, loggerFactory: loggerFactory,
            maxPathsPerBatch: maxPaths, maxInputBytesPerBatch: maxBytes
        )
    }
}
