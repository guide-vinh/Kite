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
