import CoreKit
import Foundation
@testable import Kite
import Testing

/// Review C (UX1-09 follow-up): what the user does while an optimistic move holds. A click made during the hold
/// survives a failed move (C-m2); a click on the moved row opens its diff only once git has run (C-m3); a failed read
/// after a successful move still tells the diff tabs the status the list shows (C-m4).
@MainActor
struct GitChangesOptimisticHoldTests {
    typealias Factory = GitStatusFactory

    private static let changes = [
        Factory.change("s.txt", index: .modified),
        Factory.change("m.txt", worktree: .modified),
        Factory.change("n.txt", worktree: .modified),
    ]

    /// The status after `git add -- m.txt`.
    private static let staged = Factory.status(changes: [
        Factory.change("m.txt", index: .modified),
        Factory.change("n.txt", worktree: .modified),
        Factory.change("s.txt", index: .modified),
    ])

    private static let unstagedM = GitChangeRowID(section: .unstaged, path: GitRepositoryPath("m.txt"))
    private static let stagedM = GitChangeRowID(section: .staged, path: GitRepositoryPath("m.txt"))
    private static let unstagedN = GitChangeRowID(section: .unstaged, path: GitRepositoryPath("n.txt"))
    private static let stagedS = GitChangeRowID(section: .staged, path: GitRepositoryPath("s.txt"))
    private static let stagedKey = DiffTabKey(path: GitRepositoryPath("m.txt"), side: .staged)

    private func started() async -> (fixture: WorkspaceFixture, workspace: WorkspaceViewModel) {
        let fixture = WorkspaceFixture(
            gitResult: .success(Factory.status(changes: Self.changes)), watcher: FakeFileWatcher(finishesAtOnce: true)
        )
        await fixture.diff.setResult(.success(DiffSample.oneLine))
        let workspace = fixture.makeWorkspace(project: Factory.root)
        await workspace.start()
        await workspace.git.waitUntilIdle()
        _ = await Poll.until { workspace.editorTabs.diffService != nil }
        return (fixture, workspace)
    }

    private func row(_ id: GitChangeRowID, in model: GitChangesViewModel) throws -> GitChangeRow {
        try #require(model.presentation?.rows(in: id.section).first { $0.rowID == id })
    }

    /// m.txt is back in Changes and not in Staged: the rollback is shown.
    private func isBack(_ model: GitChangesViewModel) -> Bool {
        let rows = model.presentation?.sections.flatMap(\.rows).filter { $0.path == "m.txt" } ?? []
        return rows.map(\.rowID) == [Self.unstagedM]
    }

    private func stagedReads(_ fixture: WorkspaceFixture) async -> Int {
        await fixture.diff.requests.count { $0.source == .staged }
    }

    /// The diff tab shown once the last open asked for has run and its read has ended.
    private func activeDiff(_ workspace: WorkspaceViewModel) async -> DiffTabViewModel? {
        await workspace.lastSelectTask?.value
        let diff = workspace.editorTabs.activeTab?.diff
        await diff?.waitUntilIdle()
        return diff
    }

    /// Review C-m2. Failed before the fix: the rollback put back the selection from before the move (m.txt), undoing
    /// the user's click on s.txt, whose diff tab stayed active. (n.txt, the successor the move selected, would not
    /// tell: a click on the selected row changes nothing, and restoring m.txt then keeps the list on the tab's file.)
    @Test func aClickDuringAFailedMoveKeepsItsSelection() async throws {
        let (fixture, workspace) = await started()
        let model = workspace.changes
        model.userSelected([Self.unstagedM])
        await fixture.index.setFailure(.commandFailed(exitCode: 128))
        await fixture.index.hold()
        try model.perform(.stage, on: [row(Self.unstagedM, in: model)])
        #expect(await Poll.until { await fixture.index.calls.count == 1 })
        #expect(model.selection == [Self.unstagedN], "the move selected the successor")
        model.userSelected([Self.stagedS])
        await fixture.git.hold()
        await fixture.index.release()
        #expect(await Poll.until { isBack(model) })
        #expect(model.selection == [Self.stagedS], "the user's click on s.txt stands")
        await fixture.git.release()
        #expect(await Poll.until { workspace.errorMessage != nil })
        await model.waitUntilIdle()
        #expect(model.selection == [Self.stagedS])
        #expect(await activeDiff(workspace)?.key == DiffTabKey(path: GitRepositoryPath("s.txt"), side: .staged))
    }

    /// Review C-m3. Failed before the fix: the click opened m.txt's staged diff at once, and it read
    /// `git diff --cached` while `git add` was still held.
    @Test func aClickOnTheMovedRowOpensItsDiffOnlyAfterGitRan() async throws {
        let (fixture, workspace) = await started()
        let model = workspace.changes
        await fixture.index.hold()
        try model.perform(.stage, on: [row(Self.unstagedM, in: model)])
        #expect(await Poll.until { await fixture.index.calls.count == 1 })
        model.userSelected([Self.stagedM])
        #expect(model.selection == [Self.stagedM], "the list selects the row at once")
        #expect(await activeDiff(workspace)?.key != Self.stagedKey, "no staged tab while git add runs")
        #expect(await stagedReads(fixture) == 0)
        await fixture.git.setResult(.success(Self.staged))
        await fixture.index.release()
        await model.waitUntilIdle()
        #expect(await Poll.until { workspace.editorTabs.activeTab?.diff?.key == Self.stagedKey }, "opened after git")
        #expect(await Poll.until { await stagedReads(fixture) > 0 })
    }

    /// Review C-m3: when the move fails, the click on its row opens nothing (the row is gone); a click on another row
    /// during the hold opens that row's diff at once.
    @Test func aClickOnAnotherRowDuringTheHoldOpensAtOnce() async throws {
        let (fixture, workspace) = await started()
        let model = workspace.changes
        await fixture.index.hold()
        try model.perform(.stage, on: [row(Self.unstagedM, in: model)])
        #expect(await Poll.until { await fixture.index.calls.count == 1 })
        model.userSelected([Self.stagedM])
        model.userSelected([Self.unstagedN])
        #expect(await activeDiff(workspace)?.key == DiffTabKey(path: GitRepositoryPath("n.txt"), side: .unstaged))
        await fixture.index.setFailure(.commandFailed(exitCode: 128))
        await fixture.index.release()
        await model.waitUntilIdle()
        #expect(await activeDiff(workspace)?.key == DiffTabKey(path: GitRepositoryPath("n.txt"), side: .unstaged))
        #expect(await stagedReads(fixture) == 0)
    }

    /// Review C-m4. Failed before the fix: `git add` worked but the one read after it failed, so the diff tab never
    /// heard the status the list shows and stayed on the Unstaged side.
    @Test func aFailedReadAfterTheMoveStillMovesTheDiffTab() async throws {
        let (fixture, workspace) = await started()
        let changes = workspace.changes
        let root = try #require(changes.presentation?.repositoryRoot)
        let unstaged = try row(Self.unstagedM, in: changes)
        await workspace.openDiff(of: unstaged, repository: root, pinned: false).value
        let diff = try #require(await activeDiff(workspace))
        await fixture.index.hold()
        diff.performChip()
        #expect(await Poll.until { await fixture.index.calls.count == 1 })
        await fixture.git.setResult(.failure(.commandFailed(exitCode: 128)))
        await fixture.index.release()
        await changes.waitUntilIdle()
        #expect(await Poll.until { workspace.errorMessage != nil }, "the failed read is reported")
        #expect(changes.presentation?.rows(in: .staged).contains { $0.rowID == Self.stagedM } == true)
        #expect(await Poll.until { diff.key == Self.stagedKey }, "the tab follows the list's status")
    }
}
