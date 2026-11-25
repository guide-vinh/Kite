import CoreKit
import Foundation
@testable import GitKit
import Testing

/// Exact git calls of `CLIGitWorktreeService` (fake runner).
struct GitWorktreeInvocationTests {
    private typealias Expected = ExpectedGitCall
    private static let oid = ExpectedGitCall.oid
    private static let branchRecord = "refs/heads/main\0*\0\0\u{31}\0abc\0s\0\n"

    private static func call(
        _ arguments: [String],
        timeout: Duration,
        write: Bool = false,
        in folder: URL = ExpectedGitCall.rootDirectory
    ) -> FakeProcessRunner.Call {
        FakeProcessRunner.Call(
            executable: FakeGit.executable, arguments: GitCommandRunner.globalOptions + arguments,
            environment: write ? Expected.writeEnvironment : Expected.readEnvironment,
            currentDirectory: folder, standardInput: nil, timeout: timeout
        )
    }

    private static func list(_ records: [(path: String, branch: String)]) -> String {
        records.map { "worktree \($0.path)\0HEAD \(oid)\0branch refs/heads/\($0.branch)\0\0" }.joined()
    }

    private static let contextCalls = [
        call(
            ["rev-parse", "--is-bare-repository", "--show-superproject-working-tree"],
            timeout: GitKitTiming.repositoryProbeTimeout
        ),
        call(["worktree", "list", "--porcelain", "-z"], timeout: GitKitTiming.worktreeListTimeout),
        call(
            ["for-each-ref", "--format=\(GitBranchListParser.format)", "refs/heads/"],
            timeout: GitKitTiming.branchListTimeout
        ),
        call(["symbolic-ref", "-q", "HEAD"], timeout: GitKitTiming.refQueryTimeout),
    ]

    @Test func contextCallsAndAnswers() async throws {
        let runner = FakeProcessRunner(outcomes: [
            Expected.exit(0, "false\n"), Expected.exit(0, Self.list([(FakeGit.root.path, "main")])),
            Expected.exit(0, Self.branchRecord), Expected.exit(0, "refs/heads/main\n"),
        ])

        let context = try await FakeGit.worktreeService(runner).context(for: FakeGit.root)

        #expect(await runner.calls == Self.contextCalls)
        #expect(context.currentBranch == "main")
        #expect(context.existingBranches == ["main"])
        #expect(context.existingFolderNames.isEmpty)
        #expect(context.containerFolder.path == FakeGit.base.appendingPathComponent("repo-worktrees").path)
        #expect(!context.isSubmodule)
    }

    @Test func submoduleAndDetachedAnswers() async throws {
        let runner = FakeProcessRunner(outcomes: [
            Expected.exit(0, "false\n/super\n"), Expected.exit(0, Self.list([(FakeGit.root.path, "main")])),
            Expected.exit(0, Self.branchRecord), Expected.exit(1),
        ])

        let context = try await FakeGit.worktreeService(runner).context(for: FakeGit.root)

        #expect(context.isSubmodule)
        #expect(context.currentBranch == nil)
    }

    @Test(arguments: ["", "maybe\n", "false\n/a\n/b\n", "false"])
    func malformedSetupOutputFails(_ output: String) async {
        let runner = FakeProcessRunner(outcomes: [Expected.exit(0, output)])
        await #expect(throws: GitError.self) {
            try await FakeGit.worktreeService(runner).context(for: FakeGit.root)
        }
    }

    @Test func addCalls() async throws {
        let main = FileManager.default.temporaryDirectory
            .appendingPathComponent("GitWorktreeInvocation-\(UUID().uuidString)/app", isDirectory: true)
        defer {
            // `try?` is deliberate: cleanup failure must not mask the test result; the OS purges temp dirs.
            try? FileManager.default.removeItem(at: main.deletingLastPathComponent())
        }
        let target = main.deletingLastPathComponent().appendingPathComponent("app-worktrees/feature-x").path
        let runner = FakeProcessRunner(outcomes: [
            Expected.exit(0, "false\n"), Expected.exit(0, Self.list([(main.path, "main")])),
            Expected.exit(0, Self.branchRecord), Expected.exit(0, "refs/heads/main\n"),
            Expected.found, Expected.exit(0), Expected.exit(0),
            Expected.exit(0, Self.list([(main.path, "main"), (target, "feature/x")])),
        ])

        let added = try await FakeGit.worktreeService(runner).addWorktree(branch: "feature/x", in: FakeGit.root)

        #expect(added.branch == "feature/x")
        #expect(await runner.calls == Self.contextCalls + [
            Expected.verify("HEAD"),
            Self.call(
                ["worktree", "add", "-b", "feature/x", target, "HEAD"],
                timeout: GitKitTiming.worktreeAddTimeout,
                write: true
            ),
            Self.call(
                ["config", "branch.feature/x.kiteBase", "main"],
                timeout: GitKitTiming.configTimeout,
                write: true
            ),
            Self.call(["worktree", "list", "--porcelain", "-z"], timeout: GitKitTiming.worktreeListTimeout),
        ])
    }

    @Test func failedAddCarriesGitOutput() {
        let error = CLIGitWorktreeService.failure(FakeGit.result(.exited(128), stdout: "o", stderr: "fatal: x")) {
            .worktreeAddFailed(output: $0)
        }
        #expect(error == .worktreeAddFailed(output: "ofatal: x"))
        let signaled = CLIGitWorktreeService.failure(FakeGit.result(.signaled(9))) { .worktreeAddFailed(output: $0) }
        #expect(signaled == .commandFailed(exitCode: -9))
    }

    /// Removal of `<base>/linked` (branch `work`, no recorded base, so `main`), clean or dirty.
    @Test(arguments: [false, true])
    func removeCalls(dirty: Bool) async throws {
        let linked = FakeGit.base.appendingPathComponent("linked", isDirectory: true)
        let status = dirty ? "? new.txt\0" : ""
        let runner = FakeProcessRunner(outcomes: [
            Expected.exit(0, Self.list([(FakeGit.root.path, "main"), (linked.path, "work")])),
            Expected.exit(0, status), Expected.exit(1), Expected.exit(0, "0\n"), Expected.exit(0),
        ])

        try await FakeGit.worktreeService(runner).removeWorktree(at: linked, discardingChanges: dirty)

        #expect(await runner.calls == [
            Self.call(
                ["worktree", "list", "--porcelain", "-z"],
                timeout: GitKitTiming.worktreeListTimeout,
                in: linked
            ),
            Self.call(
                ["status", "--porcelain=v2", "-z", "--untracked-files=all"],
                timeout: GitKitTiming.statusTimeout,
                in: linked
            ),
            Self.call(["config", "--get", "branch.work.kiteBase"], timeout: GitKitTiming.configTimeout, in: linked),
            Self.call(
                ["rev-list", "--count", "refs/heads/main..\(Self.oid)"],
                timeout: GitKitTiming.revListCountTimeout,
                in: linked
            ),
            Self.call(
                ["worktree", "remove"] + (dirty ? ["--force"] : []) + [linked.path],
                timeout: GitKitTiming.worktreeRemoveTimeout,
                write: true
            ),
        ])
    }

    @Test func folderThatIsNotAListedWorktreeIsNotFound() async {
        let other = FakeGit.base.appendingPathComponent("other", isDirectory: true)
        let runner = FakeProcessRunner(outcomes: [
            Expected.exit(0, Self.list([(FakeGit.root.path, "main")])), Expected.exit(0, "/elsewhere\n"),
        ])

        await #expect(throws: GitError.worktreeNotFound) {
            try await FakeGit.worktreeService(runner).removalCheck(of: other)
        }
        #expect(await runner.calls.last == Self.call(
            ["rev-parse", "--path-format=absolute", "--show-toplevel"], timeout: GitKitTiming.repositoryProbeTimeout,
            in: other
        ))
    }
}
