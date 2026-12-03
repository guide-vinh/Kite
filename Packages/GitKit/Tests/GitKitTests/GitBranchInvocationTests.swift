import CoreKit
import Foundation
@testable import GitKit
import Testing

/// Exact git calls of `CLIGitBranchService` (fake runner).
struct GitBranchInvocationTests {
    private typealias Expected = ExpectedGitCall

    @Test func branchListCall() async throws {
        let record = "refs/heads/main\0*\0\u{0}1\0abc\0s\0\n"
        let runner = FakeProcessRunner(outcomes: [FakeGit.probeSuccess, Expected.exit(0, record)])

        let branches = try await FakeGit.branchService(runner).branches(in: FakeGit.root)

        #expect(branches.map(\.name) == ["main"])
        #expect(await runner.calls == [
            Expected.probe,
            Expected.call(
                ["for-each-ref", "--sort=-committerdate", "--format=\(GitBranchListParser.format)", "refs/heads/"],
                timeout: GitKitTiming.branchListTimeout
            ),
        ])
    }

    @Test func switchCalls() async throws {
        let runner = FakeProcessRunner(outcomes: [FakeGit.probeSuccess, Expected.found, Expected.exit(0)])

        try await FakeGit.branchService(runner).switchBranch(to: "feature", in: FakeGit.root)

        #expect(await runner.calls == [
            Expected.probe,
            Expected.verify("refs/heads/feature^{commit}"),
            Expected.call(
                ["switch", "--no-guess", "feature"], timeout: GitKitTiming.switchTimeout, write: true, runsHooks: true
            ),
        ])
    }

    /// A signal is no answer from git: it keeps the general error, without output.
    @Test func switchKilledByASignalIsTheGeneralError() {
        let result = FakeGit.result(.signaled(15), stderr: "ignored")
        #expect(GitFailureClassifier.switchError(for: result) == .commandFailed(exitCode: -15))
    }

    @Test func switchOutputIsCappedAndHoldsStdoutThenStderr() {
        let stderr = String(repeating: "e", count: GitKitLimits.switchOutputMaxBytes)
        let error = GitFailureClassifier.switchError(for: FakeGit.result(.exited(1), stdout: "out", stderr: stderr))
        guard case let .switchFailed(output) = error else {
            Issue.record("expected switchFailed, got \(error)")
            return
        }
        #expect(output.utf8.count == GitKitLimits.switchOutputMaxBytes)
        #expect(output.hasPrefix("oute"))
    }

    @Test func failedSwitchRequeriesWithoutStderr() async throws {
        let status = "1 .M N... 100644 100644 100644 \(Expected.oid) \(Expected.oid) a.txt\0"
        let runner = FakeProcessRunner(outcomes: [
            FakeGit.probeSuccess, Expected.found,
            .success(FakeGit.result(.exited(1), stderr: "error: Your local changes would be overwritten")),
            Expected.found,
        ] + FakeGit.noFilterOverrides + [Expected.exit(0, status), Expected.exit(0, "a.txt\0b.txt\0")])

        await #expect(throws: GitError.wouldOverwrite(files: ["a.txt"])) {
            try await FakeGit.branchService(runner).switchBranch(to: "feature", in: FakeGit.root)
        }
        #expect(await runner.calls.suffix(5) == [Expected.verify("HEAD")] + Expected.filterGuard() + [
            Expected.call(
                ["status", "--porcelain=v2", "-z", "--untracked-files=all"],
                timeout: GitKitTiming.statusTimeout
            ),
            Expected.call(
                ["diff", "--name-only", "-z", "--no-renames", "HEAD", "refs/heads/feature", "--"],
                timeout: GitKitTiming.diffTimeout
            ),
        ])
    }

    @Test func failedSwitchOnUnbornHeadListsTargetTree() async throws {
        let status = "? a.txt\0"
        let runner = FakeProcessRunner(outcomes: [
            FakeGit.probeSuccess, Expected.found, Expected.exit(1),
            Expected.missing,
        ] + FakeGit.noFilterOverrides + [Expected.exit(0, status), Expected.exit(0, "a.txt\0")])

        await #expect(throws: GitError.wouldOverwrite(files: ["a.txt"])) {
            try await FakeGit.branchService(runner).switchBranch(to: "feature", in: FakeGit.root)
        }
        #expect(await runner.calls.last == Expected.call(
            ["ls-tree", "-r", "-z", "--name-only", "refs/heads/feature"], timeout: GitKitTiming.diffTimeout
        ))
    }

    @Test func stashAndSwitchCalls() async throws {
        let stashOid = String(repeating: "b", count: 40)
        let runner = FakeProcessRunner(outcomes: [
            FakeGit.probeSuccess, Expected.found, Expected.missing, Expected.exit(0),
            Expected.exit(0, stashOid + "\n"), Expected.exit(0),
        ])

        let outcome = try await FakeGit.branchService(runner).stashAndSwitch(to: "feature", in: FakeGit.root)

        #expect(outcome.didStash)
        #expect(await runner.calls == [
            Expected.probe,
            Expected.verify("refs/heads/feature^{commit}"),
            Expected.verify("refs/stash"),
            Expected.call(
                ["stash", "push", "--include-untracked", "-m", "kite: switch to feature"],
                timeout: GitKitTiming.stashTimeout, write: true, runsHooks: true
            ),
            Expected.verify("refs/stash"),
            Expected.call(
                ["switch", "--no-guess", "feature"], timeout: GitKitTiming.switchTimeout, write: true, runsHooks: true
            ),
        ])
    }

    @Test func createWithoutSwitchCalls() async throws {
        let runner = FakeProcessRunner(outcomes: [
            FakeGit.probeSuccess, Expected.exit(0, "new\n"), Expected.missing, Expected.found, Expected.exit(0),
        ])

        try await FakeGit.branchService(runner).createBranch(named: "new", switchToIt: false, in: FakeGit.root)

        #expect(await runner.calls == [
            Expected.probe,
            Expected.call(["check-ref-format", "--branch", "new"], timeout: GitKitTiming.refQueryTimeout),
            Expected.verify("refs/heads/new^{commit}"),
            Expected.verify("HEAD"),
            Expected.call(["branch", "new"], timeout: GitKitTiming.switchTimeout, write: true, runsHooks: true),
        ])
    }

    @Test func createAndSwitchCall() async throws {
        let runner = FakeProcessRunner(outcomes: [
            FakeGit.probeSuccess, Expected.exit(0, "new\n"), Expected.missing, Expected.exit(0),
        ])

        try await FakeGit.branchService(runner).createBranch(named: "new", switchToIt: true, in: FakeGit.root)

        #expect(await runner.calls.last == Expected.call(
            ["switch", "-c", "new"], timeout: GitKitTiming.switchTimeout, write: true, runsHooks: true
        ))
    }

    @Test func expandedNameIsInvalid() async throws {
        let runner = FakeProcessRunner(outcomes: [FakeGit.probeSuccess, Expected.exit(0, "previous\n")])

        await #expect(throws: GitError.invalidBranchName(name: "@{-1}")) {
            try await FakeGit.branchService(runner).createBranch(named: "@{-1}", switchToIt: true, in: FakeGit.root)
        }
        #expect(await runner.calls.count == 2)
    }

    /// Empty, a leading `-` and `@` (HEAD shorthand) are rejected by create, switch and stash-and-switch before any
    /// process runs.
    @Test(arguments: ["-f", "@", ""])
    func unusableNameRunsNothing(_ name: String) async throws {
        let runner = FakeProcessRunner(outcomes: [])
        let service = FakeGit.branchService(runner)

        await #expect(throws: GitError.invalidBranchName(name: name)) {
            try await service.createBranch(named: name, switchToIt: true, in: FakeGit.root)
        }
        await #expect(throws: GitError.invalidBranchName(name: name)) {
            try await service.createBranch(named: name, switchToIt: false, in: FakeGit.root)
        }
        await #expect(throws: GitError.invalidBranchName(name: name)) {
            try await service.switchBranch(to: name, in: FakeGit.root)
        }
        await #expect(throws: GitError.invalidBranchName(name: name)) {
            _ = try await service.stashAndSwitch(to: name, in: FakeGit.root)
        }
        #expect(await runner.calls.isEmpty)
    }

    @Test func nonASCIIArgumentAddsPrecomposeOption() {
        #expect(GitCommandRunner.arguments("switch", ["t\u{00ED}nh"], literalPathspecs: false)
            == ["-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null", "-c", "core.precomposeunicode=true",
                "switch", "t\u{00ED}nh"])
        #expect(GitCommandRunner.arguments("diff", ["--", "a b"], literalPathspecs: true)
            == ["-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null", "--literal-pathspecs", "diff", "--",
                "a b"])
    }
}
