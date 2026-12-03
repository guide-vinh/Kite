import CoreKit
import Foundation
@testable import GitKit
import Testing

/// Exact executable, arguments, environment, working directory and timeout of every git call.
struct GitCommandInvocationTests {
    /// `SSH_AUTH_SOCK` passes through, so ssh commit signing (`gpg.format=ssh`) and hooks that use ssh reach the agent.
    @Test func environmentIsInheritedSanitizedAndForced() async throws {
        let inherited = ShellEnvironment(shell: nil, variables: [
            "PATH": "/fake/bin",
            "HOME": "/fake/home",
            "EDITOR": "vim",
            "SSH_AUTH_SOCK": "/fake/agent.sock",
            "LC_ALL": "vi_VN.UTF-8",
            "GIT_TERMINAL_PROMPT": "1",
            "GIT_DIR": "/elsewhere/.git",
            "GIT_WORK_TREE": "/elsewhere",
            "GIT_INDEX_FILE": "/elsewhere/index",
            "GIT_COMMON_DIR": "/elsewhere/common",
            "GIT_OBJECT_DIRECTORY": "/elsewhere/objects",
            "GIT_NAMESPACE": "ns",
        ], source: .loginShell)
        let runner = FakeProcessRunner(
            outcomes: [FakeGit.probeSuccess] + FakeGit.noFilterOverrides + [.success(FakeGit.result(.exited(0)))]
        )

        _ = try await FakeGit.service(runner, environment: inherited).status(at: FakeGit.root)

        let expected = [
            "PATH": "/fake/bin",
            "HOME": "/fake/home",
            "EDITOR": "vim",
            "SSH_AUTH_SOCK": "/fake/agent.sock",
            "LC_ALL": "C",
            "GIT_TERMINAL_PROMPT": "0",
            "GIT_OPTIONAL_LOCKS": "0",
        ]
        let calls = await runner.calls
        #expect(calls.count == 4)
        #expect(calls.allSatisfy { $0.environment == expected })
    }

    @Test func probeAndStatusCalls() async throws {
        let runner = FakeProcessRunner(
            outcomes: [FakeGit.probeSuccess] + FakeGit.noFilterOverrides + [.success(FakeGit.result(.exited(0)))]
        )

        let result = try await FakeGit.service(runner).status(at: FakeGit.subfolder)

        let environment = GitEnvironment.variables(from: FakeGit.environment, readOnly: true)
        let probeArguments = GitCommandRunner.globalOptions + [
            "rev-parse", "--path-format=absolute", "--show-toplevel",
            "--git-path", "MERGE_HEAD", "--git-path", "rebase-merge", "--git-path", "rebase-apply",
        ]
        #expect(await runner.calls == [
            FakeProcessRunner.Call(
                executable: FakeGit.executable, arguments: probeArguments, environment: environment,
                currentDirectory: FakeGit.subfolder, standardInput: nil,
                timeout: GitKitTiming.repositoryProbeTimeout
            ),
        ] + ExpectedGitCall.filterGuard() + [
            FakeProcessRunner.Call(
                executable: FakeGit.executable,
                arguments: GitCommandRunner.globalOptions
                    + ["status", "--porcelain=v2", "-z", "--branch", "--untracked-files=all"],
                environment: environment,
                currentDirectory: URL(fileURLWithPath: FakeGit.root.path, isDirectory: true),
                standardInput: nil,
                timeout: GitKitTiming.statusTimeout
            ),
        ])
        #expect(result == GitRepositoryStatus(
            root: URL(fileURLWithPath: FakeGit.root.path, isDirectory: true),
            status: GitStatus(branch: nil, changes: []),
            operation: .none
        ))
    }

    @Test func checkIgnoreCall() async throws {
        let runner = FakeProcessRunner(outcomes: [.success(FakeGit.result(.exited(0), stdout: "-x.log\0"))])
        let file = FakeGit.root.appendingPathComponent("-x.log")

        let ignored = try await FakeGit.checker(runner).ignoredPaths([file], repositoryRoot: FakeGit.root)

        #expect(ignored == [file])
        #expect(await runner.calls == [
            FakeProcessRunner.Call(
                executable: FakeGit.executable,
                arguments: GitCommandRunner.globalOptions + ["check-ignore", "-z", "--stdin"],
                environment: GitEnvironment.variables(from: FakeGit.environment, readOnly: true),
                currentDirectory: FakeGit.root, standardInput: Data("-x.log\0".utf8),
                timeout: GitKitTiming.checkIgnoreTimeout
            ),
        ])
    }

    @Test func environmentWithoutReadOnlyHasNoOptionalLocksOverride() {
        let variables = GitEnvironment.variables(from: FakeGit.environment, readOnly: false)
        #expect(variables["GIT_OPTIONAL_LOCKS"] == nil)
        #expect(variables["GIT_TERMINAL_PROMPT"] == "0")
        #expect(variables["LC_ALL"] == "C")
    }
}
