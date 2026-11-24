import CoreKit
import Foundation
@testable import Kite
import Testing

/// Review B (UX1-09 follow-up): an optimistic stage leaves the open diff tab alone until git has run (B-M1); a failed
/// optimistic move gives back the selection and its section, for a row and for the diff header's chip (B-M2); two
/// operations queued on one row run in order (B-m13).
@MainActor
struct GitChangesOptimisticRollbackTests {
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

    /// Opens m.txt's unstaged diff in the active tab, loaded.
    private func openDiff(_ workspace: WorkspaceViewModel) async throws -> DiffTabViewModel {
        let changes = workspace.changes
        let root = try #require(changes.presentation?.repositoryRoot)
        let unstaged = try row(Self.unstagedM, in: changes)
        await workspace.openDiff(of: unstaged, repository: root, pinned: false).value
        let diff = try #require(workspace.editorTabs.activeTab?.diff)
        await diff.waitUntilIdle()
        return diff
    }

    /// m.txt is back in Changes and not in Staged: the rollback is shown.
    private func isBack(_ model: GitChangesViewModel) -> Bool {
        let rows = model.presentation?.sections.flatMap(\.rows).filter { $0.path == "m.txt" } ?? []
        return rows.map(\.rowID) == [Self.unstagedM]
    }

    private func stagedReads(_ fixture: WorkspaceFixture) async -> Int {
        await fixture.diff.requests.count { $0.source == .staged }
    }

    /// Failed before the fix: the optimistic status reached the diff tabs, so the tab moved to Staged and read
    /// `git diff --cached` while `git add` was still held.
    @Test func theDiffTabReadsTheStagedSideOnlyAfterGitRan() async throws {
        let (fixture, workspace) = await started()
        let diff = try await openDiff(workspace)
        await fixture.index.hold()
        diff.performChip()
        #expect(await Poll.until { await fixture.index.calls.count == 1 })
        #expect(workspace.changes.presentation?.rows(in: .staged).contains { $0.rowID == Self.stagedM } == true)
        await diff.waitUntilIdle()
        #expect(diff.key.side == .unstaged, "the tab waits for git")
        #expect(await stagedReads(fixture) == 0, "no staged diff read before git add returned")
        await fixture.git.setResult(.success(Self.staged))
        await fixture.index.release()
        await workspace.changes.waitUntilIdle()
        #expect(await Poll.until { diff.key.side == .staged }, "the real status moves the tab")
        #expect(await Poll.until { await stagedReads(fixture) > 0 })
    }

    /// Failed before the fix: the successor rule had picked n.txt during the move, and it stayed selected.
    @Test func aFailedRowMoveGivesTheSelectionBack() async throws {
        let (fixture, workspace) = await started()
        let model = workspace.changes
        model.userSelected([Self.unstagedM])
        await fixture.index.setFailure(.commandFailed(exitCode: 128))
        await fixture.index.hold()
        try model.perform(.stage, on: [row(Self.unstagedM, in: model)])
        #expect(await Poll.until { await fixture.index.calls.count == 1 })
        #expect(!model.selection.contains(Self.unstagedM), "the row moved away")
        await fixture.git.hold()
        await fixture.index.release()
        #expect(await Poll.until { isBack(model) }, "the rollback shows while the fresh read waits")
        #expect(model.selection == [Self.unstagedM], "the failed row is selected again")
        await fixture.git.release()
        #expect(await Poll.until { workspace.errorMessage != nil })
        await model.waitUntilIdle()
        #expect(model.selection == [Self.unstagedM])
    }

    /// Failed before the fix: the chip's move selected the staged row, the rollback removed it, and the successor
    /// rule selected s.txt, while the tab still showed m.txt.
    @Test func aFailedChipMoveKeepsTheListAndTheTabOnOneFile() async throws {
        let (fixture, workspace) = await started()
        let model = workspace.changes
        let diff = try await openDiff(workspace)
        #expect(model.selection == [Self.unstagedM])
        await fixture.index.setFailure(.commandFailed(exitCode: 128))
        await fixture.index.hold()
        diff.performChip()
        #expect(await Poll.until { await fixture.index.calls.count == 1 })
        await fixture.git.hold()
        await fixture.index.release()
        #expect(await Poll.until { isBack(model) })
        #expect(model.selection == [Self.unstagedM], "the list is back on the tab's file")
        #expect(diff.key == DiffTabKey(path: GitRepositoryPath("m.txt"), side: .unstaged))
        await fixture.git.release()
        #expect(await Poll.until { workspace.errorMessage != nil })
        await model.waitUntilIdle()
        #expect(model.selection == [Self.unstagedM])
        model.selectSection()
        #expect(
            model.selection == [Self.unstagedM, GitChangeRowID(section: .unstaged, path: GitRepositoryPath("n.txt"))],
            "⌘A selects in the row's own section again"
        )
    }

    /// Review B-m1: `git add` failed because the file went away meanwhile (deleted and committed from the terminal,
    /// say). The fresh read no longer lists it, so nothing is reported, as the status-first path skips such a file.
    @Test func aFailureForAFileThatChangedMeanwhileIsNotReported() async throws {
        let (fixture, workspace) = await started()
        let model = workspace.changes
        await fixture.index.setFailure(.commandFailed(exitCode: 128))
        let gone = Self.changes.filter { $0.path != "m.txt" }
        await fixture.git.setResult(.success(Factory.status(changes: gone)))
        try model.perform(.stage, on: [row(Self.unstagedM, in: model)])
        await model.waitUntilIdle()
        #expect(await fixture.index.calls.count == 1)
        #expect(workspace.errorMessage == nil)
        #expect(model.presentation?.sections.flatMap(\.rows).contains { $0.path == "m.txt" } == false)
    }

    /// Stage, then unstage the same row before `git add` returned: both run, in order, each from the status shown.
    @Test func twoQueuedMovesOfOneRowRunInOrder() async throws {
        let (fixture, workspace) = await started()
        let model = workspace.changes
        let m = GitRepositoryPath("m.txt")
        await fixture.index.hold()
        try model.perform(.stage, on: [row(Self.unstagedM, in: model)])
        #expect(await Poll.until { await fixture.index.calls.count == 1 })
        try model.perform(.unstage, on: [row(Self.stagedM, in: model)])
        await fixture.index.release()
        #expect(await Poll.until { await fixture.index.calls.count == 2 })
        await model.waitUntilIdle()
        #expect(await fixture.index.calls == [.stage([m]), .unstage([m])])
        #expect(model.presentation?.rows(in: .unstaged).map(\.path) == ["m.txt", "n.txt"])
        #expect(workspace.errorMessage == nil)
    }
}
