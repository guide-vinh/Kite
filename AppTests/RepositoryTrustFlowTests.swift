import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// GITTRUST at each user-started git action: Cancel runs nothing, "Run Without Repository Hooks" takes the service's
/// hookless copy, Trust runs the standard one and is not asked again. Fakes only.
@MainActor
struct RepositoryTrustFlowTests {
    typealias Samples = RepositoryTrustSamples

    private let trust = RepositoryTrustViewModel(store: FakeSettingsStore())

    private func gate(_ report: RepositoryCodeReport = Samples.everyAction) -> RepositoryTrustGate {
        RepositoryTrustGate(inspector: FakeRepositoryCodeInspector(.success(report)), prompter: trust)
    }

    /// Waits for the open question and answers it.
    private func answer(_ reply: (RepositoryTrustViewModel, RepositoryTrustRequest) -> Void) async throws {
        #expect(await Poll.until { !trust.requests.isEmpty })
        let request = try #require(trust.requests.first)
        reply(trust, request)
    }

    private func workspace() async -> (WorkspaceFixture, WorkspaceViewModel) {
        let status = GitStatusFactory.status(changes: [
            GitStatusFactory.change("m.txt", worktree: .modified), GitStatusFactory.change("s.txt", index: .modified),
        ])
        var fixture = WorkspaceFixture(gitResult: .success(status), watcher: FakeFileWatcher(finishesAtOnce: true))
        fixture.trust = gate()
        let workspace = fixture.makeWorkspace(project: GitStatusFactory.root)
        await workspace.start()
        await workspace.git.waitUntilIdle()
        return (fixture, workspace)
    }

    // MARK: Changes panel

    @Test func aCancelledStageRunsNothing() async throws {
        let (fixture, workspace) = await workspace()
        workspace.changes.stageAll()
        try await answer { $0.cancel($1) }
        await workspace.changes.waitUntilIdle()

        #expect(await fixture.index.calls.isEmpty)
        #expect(workspace.errors.error == nil)
    }

    @Test func stagingWithoutHooksUsesTheHooklessService() async throws {
        let (fixture, workspace) = await workspace()
        workspace.changes.stageAll()
        try await answer { $0.runWithoutHooks($1) }
        await workspace.changes.waitUntilIdle()

        #expect(await fixture.index.calls == [.stageAll])
        #expect(await fixture.index.hooklessCalls == [.stageAll])
    }

    @Test func aTrustedRepositoryIsNotAskedAgain() async throws {
        let (fixture, workspace) = await workspace()
        workspace.changes.stageAll()
        try await answer { $0.trust($1) }
        await workspace.changes.waitUntilIdle()
        workspace.changes.unstageAll()
        await workspace.changes.waitUntilIdle()

        #expect(await fixture.index.calls == [.stageAll, .unstageAll])
        #expect(await fixture.index.hooklessCalls.isEmpty)
        #expect(trust.requests.isEmpty)
    }

    // MARK: Commit

    @Test func aCancelledCommitRunsNothingAndShowsNothing() async throws {
        let (fixture, workspace) = await workspace()
        let commit = workspace.commit
        commit.draft = "Subject"
        commit.commit()
        try await answer { $0.cancel($1) }
        await commit.waitUntilIdle()

        #expect(await fixture.commit.calls.isEmpty)
        #expect(commit.failure == nil)
        #expect(commit.draft == "Subject")
        #expect(!commit.isCommitting)
    }

    @Test func aCommitWithoutHooksUsesTheHooklessService() async throws {
        let (fixture, workspace) = await workspace()
        let commit = workspace.commit
        commit.draft = "Subject"
        commit.commit()
        try await answer { $0.runWithoutHooks($1) }
        await commit.waitUntilIdle()

        #expect(await fixture.commit.calls == [.init(message: "Subject", amend: false)])
        #expect(await fixture.commit.hooklessCalls == 1)
    }

    // MARK: Branch popup

    @Test func aCancelledSwitchRunsNothingAndClosesThePopup() async throws {
        let branches = [
            GitBranch(
                name: "main", isCurrent: true, upstream: nil, lastCommitDate: .distantPast, subject: "s",
                shortOID: "abc1234"
            ),
            GitBranch(
                name: "other", isCurrent: false, upstream: nil, lastCommitDate: .distantPast, subject: "s",
                shortOID: "def5678"
            ),
        ]
        let fixture = await BranchPopupFixture(branches: branches, status: GitStatusFactory.status(changes: []))
        fixture.popup.attach(fixture.service, trust: gate(Samples.mixed))
        await fixture.open()
        fixture.popup.confirm()
        try await answer { $0.cancel($1) }
        await fixture.popup.waitUntilOperationEnds()

        #expect(fixture.service.calls == [.branches])
        #expect(!fixture.popup.isPresented)
    }

    // MARK: Worktrees

    @Test func aCancelledRemovalShowsNoDialogAndRemovesNothing() async throws {
        let service = FakeWorktreeService(context: .success(WorktreeFixtures.context(linked: true)))
        await service.script(check: .success(WorktreeFixtures.check()))
        let gate = gate()
        let removal = WorktreeRemovalViewModel(.init(
            service: { service }, closeProject: { _ in .closed }, report: { _, _ in }, forgetRecent: { _ in },
            worktreesChanged: { _, _ in }, logger: WorkspaceFixture.logger, trust: { gate }
        ))
        let begun = Task {
            await removal.begin(
                WorktreeFixtures.linked, mainWorktree: WorktreeFixtures.main, origin: WorktreeFixtures.main, errors: nil
            )
        }
        try await answer { $0.cancel($1) }
        await begun.value

        #expect(removal.prompt == nil)
        #expect(await service.removals.isEmpty)
    }

    @Test func aRemovalTrustedFirstThenConfirmedRemoves() async throws {
        let service = FakeWorktreeService(context: .success(WorktreeFixtures.context(linked: true)))
        await service.script(check: .success(WorktreeFixtures.check()))
        let gate = gate()
        let removal = WorktreeRemovalViewModel(.init(
            service: { service }, closeProject: { _ in .closed }, report: { _, _ in }, forgetRecent: { _ in },
            worktreesChanged: { _, _ in }, logger: WorkspaceFixture.logger, trust: { gate }
        ))
        let begun = Task {
            await removal.begin(
                WorktreeFixtures.linked, mainWorktree: WorktreeFixtures.main, origin: WorktreeFixtures.main, errors: nil
            )
        }
        try await answer { $0.trust($1) }
        await begun.value
        let prompt = try #require(removal.prompt)
        await removal.confirm(prompt)

        #expect(await service.removals.map(\.consent) == [.clean])
    }

    @Test func onlyDialogsThatCanRemoveAskForTrust() {
        #expect(!WorktreeRemovalStep.refusedMain(WorktreeFixtures.check(isMain: true)).canLeadToRemoval)
        #expect(WorktreeRemovalStep.confirm(WorktreeFixtures.check()).canLeadToRemoval)
    }
}
