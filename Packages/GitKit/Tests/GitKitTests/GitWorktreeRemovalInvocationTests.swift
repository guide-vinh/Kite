import CoreKit
import Foundation
@testable import GitKit
import Testing

/// Exact git calls of `CLIGitWorktreeService.removeWorktree(at:consent:)` and of an add whose base record fails (fake
/// runner): `--force` only for a dirty tree with `.discardingChanges`, none for a clean tree with unmerged commits, and
/// nothing removed when the consent does not match the fresh check.
struct GitWorktreeRemovalInvocationTests {
    private typealias Expected = ExpectedGitCall
    private typealias Calls = GitWorktreeInvocationTests

    private static let linked = FakeGit.base.appendingPathComponent("linked", isDirectory: true)

    /// The worktree's state the fake git reports, and the consent the caller passes.
    struct Case: Sendable, CustomTestStringConvertible {
        let dirty: Bool
        let unmerged: Int
        let consent: GitWorktreeRemovalConsent

        var testDescription: String {
            "dirty \(dirty), unmerged \(unmerged), \(consent)"
        }
    }

    /// The fresh check of `<base>/linked` (branch `work`, no recorded base, so `main`), then the removal.
    private static func runner(dirty: Bool, unmerged: Int) -> FakeProcessRunner {
        FakeProcessRunner(outcomes: [
            Expected.exit(0, Calls.list([(FakeGit.root.path, "main"), (linked.path, "work")])),
        ] + FakeGit.noFilterOverrides + [
            Expected.exit(0, dirty ? "? new.txt\0" : ""), Expected.exit(1), Expected.exit(0, "\(unmerged)\n"),
            Expected.exit(0),
        ])
    }

    private static let checkCalls = [
        Calls.call(["worktree", "list", "--porcelain", "-z"], timeout: GitKitTiming.worktreeListTimeout, in: linked),
        Calls.call(
            [RepositoryFilterGuard.configSubcommand] + RepositoryFilterGuard.filterKeysArguments,
            timeout: GitKitTiming.configTimeout, in: linked
        ),
        Calls.call(
            [RepositoryFilterGuard.lsFilesSubcommand] + RepositoryFilterGuard.stageArguments,
            timeout: GitKitTiming.lsFilesTimeout, in: linked
        ),
        Calls.call(
            ["status", "--porcelain=v2", "-z", "--untracked-files=all"], timeout: GitKitTiming.statusTimeout,
            in: linked
        ),
        Calls.call(["config", "--get", "branch.work.kiteBase"], timeout: GitKitTiming.configTimeout, in: linked),
        Calls.call(
            ["rev-list", "--count", "refs/heads/main..\(Calls.oid)"], timeout: GitKitTiming.revListCountTimeout,
            in: linked
        ),
    ]

    private static func removeCall(force: Bool) -> FakeProcessRunner.Call {
        Calls.call(
            ["worktree", "remove"] + (force ? ["--force"] : []) + [linked.path],
            timeout: GitKitTiming.worktreeRemoveTimeout, write: true, runsHooks: true
        )
    }

    @Test(arguments: [
        Case(dirty: false, unmerged: 0, consent: .clean),
        Case(dirty: false, unmerged: 2, consent: .keepingUnmergedCommits),
        Case(dirty: true, unmerged: 0, consent: .discardingChanges),
        Case(dirty: true, unmerged: 2, consent: .discardingChanges),
    ])
    func aMatchingConsentRemovesWithForceOnlyWhenDiscarding(_ item: Case) async throws {
        let runner = Self.runner(dirty: item.dirty, unmerged: item.unmerged)

        try await FakeGit.worktreeService(runner).removeWorktree(at: Self.linked, consent: item.consent)

        #expect(await runner.calls == Self.checkCalls + [Self.removeCall(force: item.consent == .discardingChanges)])
    }

    @Test(arguments: [
        Case(dirty: true, unmerged: 0, consent: .keepingUnmergedCommits),
        Case(dirty: true, unmerged: 2, consent: .keepingUnmergedCommits),
        Case(dirty: true, unmerged: 0, consent: .clean),
        Case(dirty: false, unmerged: 2, consent: .clean),
        Case(dirty: false, unmerged: 2, consent: .discardingChanges),
        Case(dirty: false, unmerged: 0, consent: .discardingChanges),
        Case(dirty: false, unmerged: 0, consent: .keepingUnmergedCommits),
    ])
    func aConsentThatDoesNotMatchTheFreshCheckRunsNoRemoval(_ item: Case) async {
        let runner = Self.runner(dirty: item.dirty, unmerged: item.unmerged)

        await #expect(throws: GitError.worktreeNotRemovable(
            changedFileCount: item.dirty ? 1 : 0, unmergedCommitCount: item.unmerged
        )) {
            try await FakeGit.worktreeService(runner).removeWorktree(at: Self.linked, consent: item.consent)
        }
        #expect(await runner.calls == Self.checkCalls, "only the check ran: no `worktree remove`, never `--force`")
    }

    /// `worktree add` succeeded, the `kiteBase` config write failed: the worktree counts as created.
    @Test func aFailedBaseRecordThrowsBaseNotRecordedAfterTheAdd() async throws {
        let main = FileManager.default.temporaryDirectory
            .appendingPathComponent("GitWorktreeBaseRecord-\(UUID().uuidString)/app", isDirectory: true)
        defer {
            // `try?` is deliberate: cleanup failure must not mask the test result; the OS purges temp dirs.
            try? FileManager.default.removeItem(at: main.deletingLastPathComponent())
        }
        let target = main.deletingLastPathComponent().appendingPathComponent("app-worktrees/feature-x").path
        let runner = FakeProcessRunner(outcomes: [
            Expected.exit(0, "false\n"), Expected.exit(0, Calls.list([(main.path, "main")])),
            Expected.exit(0, Calls.branchRecord), Expected.exit(0, "refs/heads/main\n"),
            Expected.found, Expected.exit(0),
            .success(FakeGit.result(.exited(255), stderr: "error: could not lock config file")),
        ])

        await #expect(throws: GitError.worktreeBaseNotRecorded) {
            try await FakeGit.worktreeService(runner).addWorktree(branch: "feature/x", in: FakeGit.root)
        }

        let calls = await runner.calls
        #expect(calls == Calls.contextCalls + [
            Expected.verify("HEAD"),
            Calls.call(
                ["worktree", "add", "-b", "feature/x", target, "HEAD"], timeout: GitKitTiming.worktreeAddTimeout,
                write: true, runsHooks: true
            ),
            Calls.call(
                ["config", "branch.feature/x.kiteBase", "main"], timeout: GitKitTiming.configTimeout, write: true
            ),
        ], "`worktree add` ran, then the failed config write; nothing after it")
    }
}
