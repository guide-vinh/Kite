import CoreKit
import Foundation
@testable import GitKit

/// Expected `FakeProcessRunner.Call`s for the management services, spelled out literally.
enum ExpectedGitCall {
    static let oid = "0123456789abcdef0123456789abcdef01234567"
    static let rootDirectory = URL(fileURLWithPath: FakeGit.root.path, isDirectory: true)
    static let readEnvironment = GitEnvironment.variables(from: FakeGit.environment, readOnly: true)
    static let writeEnvironment = GitEnvironment.variables(from: FakeGit.environment, readOnly: false)
    static let probeArguments = [
        "rev-parse", "--path-format=absolute", "--show-toplevel",
        "--git-path", "MERGE_HEAD", "--git-path", "rebase-merge", "--git-path", "rebase-apply",
    ]

    static var probe: FakeProcessRunner.Call {
        FakeProcessRunner.Call(
            executable: FakeGit.executable, arguments: GitCommandRunner.globalOptions + probeArguments,
            environment: readEnvironment, currentDirectory: FakeGit.root, standardInput: nil,
            timeout: GitKitTiming.repositoryProbeTimeout
        )
    }

    /// A git call in the repository root. `arguments` start with the subcommand. `runsHooks`: a command the user
    /// starts, which keeps the repository's hooks (no `core.hooksPath` override).
    static func call(
        _ arguments: [String],
        timeout: Duration,
        write: Bool = false,
        literal: Bool = false,
        runsHooks: Bool = false,
        standardInput: Data? = nil
    ) -> FakeProcessRunner.Call {
        let options = runsHooks ? GitCommandRunner.fsmonitorOptions : GitCommandRunner.globalOptions
        return FakeProcessRunner.Call(
            executable: FakeGit.executable,
            arguments: options + (literal ? ["--literal-pathspecs"] : []) + arguments,
            environment: write ? writeEnvironment : readEnvironment,
            currentDirectory: rootDirectory, standardInput: standardInput, timeout: timeout
        )
    }

    /// `RepositoryFilterGuard`'s calls in `directory` (`git config` for filter keys, `git ls-files --stage`).
    static func filterGuard(in directory: URL = rootDirectory) -> [FakeProcessRunner.Call] {
        [
            (
                RepositoryFilterGuard.configSubcommand,
                RepositoryFilterGuard.filterKeysArguments,
                GitKitTiming.configTimeout
            ),
            (
                RepositoryFilterGuard.lsFilesSubcommand,
                RepositoryFilterGuard.stageArguments,
                GitKitTiming.lsFilesTimeout
            ),
        ].map { subcommand, arguments, timeout in
            FakeProcessRunner.Call(
                executable: FakeGit.executable, arguments: GitCommandRunner.globalOptions + [subcommand] + arguments,
                environment: readEnvironment, currentDirectory: directory, standardInput: nil, timeout: timeout
            )
        }
    }

    static func verify(_ ref: String) -> FakeProcessRunner.Call {
        call(["rev-parse", "--verify", "--quiet", ref], timeout: GitKitTiming.refQueryTimeout)
    }

    static func exit(_ code: Int32, _ stdout: String = "") -> Result<ProcessResult, ProcessError> {
        .success(FakeGit.result(.exited(code), stdout: stdout))
    }

    static var found: Result<ProcessResult, ProcessError> {
        exit(0, oid + "\n")
    }

    static var missing: Result<ProcessResult, ProcessError> {
        exit(1)
    }
}
