import CoreKit
import Foundation
@testable import Kite
import Testing

/// UX1-09: staging or unstaging one plain row moves it at once, before `git add` returns and with no status read
/// first; the refresh after it reconciles; a failure moves it back and shows the error. Several rows keep the
/// status-first path.
@MainActor
struct GitChangesOptimisticTests {
    typealias Factory = GitStatusFactory

    private static let changes = [
        Factory.change("s.txt", index: .modified),
        Factory.change("m.txt", worktree: .modified),
        Factory.change("n.txt", worktree: .modified),
        Factory.change("u.txt", worktree: .untracked, kind: .untracked),
    ]

    private func started() async -> (fixture: WorkspaceFixture, workspace: WorkspaceViewModel) {
        let status = Factory.status(changes: Self.changes)
        let fixture = WorkspaceFixture(gitResult: .success(status), watcher: FakeFileWatcher(finishesAtOnce: true))
        let workspace = fixture.makeWorkspace(project: Factory.root)
        await workspace.start()
        await workspace.git.waitUntilIdle()
        return (fixture, workspace)
    }

    private func row(_ path: String, _ section: GitSectionKind, in model: GitChangesViewModel) throws -> GitChangeRow {
        try #require(model.presentation?.rows(in: section).first { $0.path == path })
    }

    private func paths(_ section: GitSectionKind, in model: GitChangesViewModel) -> [String] {
        model.presentation?.rows(in: section).map(\.path) ?? []
    }

    /// Failed before UX1-09: the row stayed in Changes until the status read, `git add` and the refresh had all run.
    @Test func aStagedRowMovesBeforeGitAddReturns() async throws {
        let (fixture, workspace) = await started()
        let model = workspace.changes
        let statusReads = await fixture.git.callCount
        await fixture.index.hold()
        try model.perform(.stage, on: [row("m.txt", .unstaged, in: model)])
        #expect(await Poll.until { await fixture.index.calls == [.stage([GitRepositoryPath("m.txt")])] })
        #expect(paths(.staged, in: model) == ["m.txt", "s.txt"], "moved while git add still runs")
        #expect(paths(.unstaged, in: model) == ["n.txt"])
        #expect(await fixture.git.callCount == statusReads, "no status read before git add")
        let after = [Factory.change("s.txt", index: .modified), Factory.change("m.txt", index: .modified)]
            + Self.changes.suffix(2)
        await fixture.git.setResult(.success(Factory.status(changes: after.sorted { $0.path < $1.path })))
        await fixture.index.release()
        await model.waitUntilIdle()
        #expect(await fixture.git.callCount == statusReads + 1, "the refresh only")
        #expect(paths(.staged, in: model) == ["m.txt", "s.txt"])
        #expect(workspace.errorMessage == nil)
    }

    @Test func anUntrackedFileIsStagedAtOnceAndAStagedOneUnstaged() async throws {
        let (fixture, workspace) = await started()
        let model = workspace.changes
        await fixture.index.hold()
        try model.perform(.stage, on: [row("u.txt", .untracked, in: model)])
        #expect(await Poll.until { await fixture.index.calls.count == 1 })
        #expect(paths(.staged, in: model).contains("u.txt"))
        #expect(paths(.untracked, in: model).isEmpty)
        await fixture.index.release()
        await model.waitUntilIdle()
        await fixture.index.hold()
        try model.perform(.unstage, on: [row("s.txt", .staged, in: model)])
        #expect(await Poll.until { await fixture.index.calls.count == 2 })
        #expect(paths(.unstaged, in: model).contains("s.txt"))
        await fixture.index.release()
        await model.waitUntilIdle()
    }

    /// The fake status is held, so what shows first is the rollback itself; the error waits for one fresh read that
    /// still lists the row (review B-m1), and the refresh after it shows what git says (review B-m13).
    @Test func aFailureMovesTheRowBackAndShowsTheError() async throws {
        let (fixture, workspace) = await started()
        let model = workspace.changes
        await fixture.index.setFailure(.commandFailed(exitCode: 128))
        await fixture.index.hold()
        try model.perform(.stage, on: [row("m.txt", .unstaged, in: model)])
        #expect(await Poll.until { await fixture.index.calls.count == 1 })
        #expect(paths(.staged, in: model).contains("m.txt"))
        await fixture.git.hold()
        await fixture.index.release()
        #expect(await Poll.until { paths(.unstaged, in: model) == ["m.txt", "n.txt"] }, "back where it was")
        #expect(paths(.staged, in: model) == ["s.txt"])
        #expect(workspace.errorMessage == nil, "not before the fresh read")
        let elsewhere = Self.changes.filter { $0.path != "n.txt" } // Changed meanwhile, outside Kite.
        await fixture.git.setResult(.success(Factory.status(changes: elsewhere)))
        await fixture.git.release()
        #expect(await Poll.until { workspace.errorMessage != nil })
        #expect(workspace.errorMessage == BranchPopupText.failure(.commandFailed(exitCode: 128), during: .staging))
        await model.waitUntilIdle()
        #expect(paths(.unstaged, in: model) == ["m.txt"], "the refresh after the failure shows git's status")
    }

    /// A refresh that reads while `git add` runs may predate it: it must not put the row back for a moment.
    @Test func aRefreshDuringTheOperationDoesNotPutTheRowBack() async throws {
        let (fixture, workspace) = await started()
        let model = workspace.changes
        await fixture.index.hold()
        try model.perform(.stage, on: [row("m.txt", .unstaged, in: model)])
        #expect(await Poll.until { await fixture.index.calls.count == 1 })
        let reads = await fixture.git.callCount
        workspace.git.requestRefresh() // Still says m.txt is unstaged.
        await workspace.git.waitUntilIdle()
        #expect(await fixture.git.callCount == reads + 1)
        #expect(paths(.staged, in: model).contains("m.txt"), "the stale read was not shown")
        await fixture.index.release()
        await model.waitUntilIdle()
        #expect(await fixture.git.callCount == reads + 2, "a fresh read after the operation")
    }

    @Test func severalRowsStillReadTheStatusFirst() async throws {
        let (fixture, workspace) = await started()
        let model = workspace.changes
        let reads = await fixture.git.callCount
        await fixture.index.hold()
        try model.perform(.stage, on: [row("m.txt", .unstaged, in: model), row("n.txt", .unstaged, in: model)])
        #expect(await Poll.until { await fixture.index.calls.count == 1 })
        #expect(await fixture.git.callCount == reads + 1, "the operation's own status read")
        #expect(paths(.unstaged, in: model) == ["m.txt", "n.txt"], "no optimistic move for several rows")
        await fixture.index.release()
        await model.waitUntilIdle()
        #expect(await fixture.git.callCount == reads + 2)
    }
}
