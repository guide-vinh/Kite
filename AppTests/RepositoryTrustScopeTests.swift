import CoreKit
import Foundation
@testable import Kite
import Testing

/// Audit 0.1.10 D1: the trust step asks only about the code the action's git command can run, and lists only that.
@MainActor
struct RepositoryTrustScopeTests {
    typealias Samples = RepositoryTrustSamples

    private static func report(hooks: [String], commands: [String] = []) -> RepositoryCodeReport {
        RepositoryCodeReport(
            repositoryID: Samples.repositoryID,
            items: hooks.map { RepositoryCodeItem(kind: .hook, name: $0) }
                + commands.map { RepositoryCodeItem(kind: .command, name: $0, value: "run-it") }
        )
    }

    private static func names(_ action: RepositoryTrustAction, _ report: RepositoryCodeReport) -> [String] {
        action.code(in: report).map(\.name)
    }

    @Test func aPreCommitHookConcernsCommitOnly() {
        let report = Self.report(hooks: ["pre-commit"])
        for action in RepositoryTrustAction.allCases {
            #expect(Self.names(action, report) == (action == .commit ? ["pre-commit"] : []), "\(action)")
        }
    }

    @Test func eachActionListsTheHooksGitRunsForIt() {
        let report = Self.report(hooks: [
            "commit-msg", "post-checkout", "post-commit", "post-index-change", "pre-push", "pre-rebase",
        ])
        #expect(Self.names(.stage, report) == ["post-index-change"])
        #expect(Self.names(.unstage, report) == ["post-index-change"])
        #expect(Self.names(.commit, report) == ["commit-msg", "post-commit", "post-index-change"])
        #expect(Self.names(.switchBranch, report) == ["post-checkout", "post-index-change"])
        #expect(Self.names(.addWorktree, report) == ["post-checkout", "post-index-change"])
        #expect(Self.names(.removeWorktree, report) == ["post-index-change"])
    }

    @Test func pushAndRebaseHooksNeverAsk() {
        let report = Self.report(hooks: ["pre-push", "pre-rebase", "pre-merge-commit", "post-merge"])
        for action in RepositoryTrustAction.allCases {
            #expect(action.code(in: report).isEmpty, "\(action)")
        }
    }

    @Test func theHooksFolderIsListedOnlyWithARelevantHook() {
        #expect(Self.names(.commit, Samples.hooksOnly) == ["core.hookspath", "pre-commit"])
        #expect(Self.names(.stage, Samples.hooksOnly).isEmpty)
    }

    @Test func commandsFollowTheAction() {
        let report = Self.report(hooks: [], commands: ["gpg.program", "filter.vault.clean", "diff.img.textconv"])
        #expect(Self.names(.commit, report) == ["gpg.program", "filter.vault.clean"])
        #expect(Self.names(.stage, report) == ["filter.vault.clean"])
        #expect(Self.names(.removeWorktree, report) == ["filter.vault.clean"])
    }

    @Test func runWithoutHooksFollowsTheListedItems() {
        let request = Samples.request(Samples.mixed, action: .stage)
        #expect(request.shownItems.map(\.name) == ["filter.vault.clean"])
        #expect(!request.offersRunWithoutHooks)
        let commit = Samples.request(Self.report(hooks: ["pre-commit"], commands: ["diff.x.textconv"]))
        #expect(commit.offersRunWithoutHooks)
    }

    @Test func stagingInARepositoryWithOnlyAPreCommitHookDoesNotAsk() async throws {
        let trust = RepositoryTrustViewModel(store: FakeSettingsStore())
        let gate = RepositoryTrustGate(
            inspector: FakeRepositoryCodeInspector(.success(Self.report(hooks: ["pre-commit"]))), prompter: trust
        )
        let finished = Finished()
        let decided = Task {
            defer { finished.value = true }
            return try await gate.authorize(.stage, in: Samples.project, origin: Samples.project)
        }
        _ = await Poll.until { finished.value || !trust.requests.isEmpty }
        #expect(trust.requests.isEmpty, "no question")
        for request in trust.requests {
            trust.cancel(request) // Unblocks the action when it asked.
        }
        #expect(try await decided.value == .withRepositoryHooks)
    }
}

/// Whether the action's authorization returned (it waits forever on an unanswered question).
@MainActor
private final class Finished {
    var value = false
}
