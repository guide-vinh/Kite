import CoreKit
import Foundation
@testable import Kite
import Testing

/// "Against <base>" in a linked worktree's Changes panel (G5-C) over fakes: the choice only for a worktree with a base,
/// the merge base's tree as the baseline of G2's `changes(since:)`, the notice, the base read again while shown, a base
/// that goes away, read-only rows that open the same diff tabs, and failures.
@MainActor
struct BaseChangesViewModelTests {
    private typealias Factory = GitStatusFactory
    private static let nowTree = FakeGitSnapshotService.tree("b")
    private static let mergeBase = try! GitCommitID(hex: "1a2b3c4d" + String(repeating: "e", count: 32))
    private static let base = GitWorktreeBase(
        branch: "main", mergeBase: mergeBase, tree: FakeGitSnapshotService.tree("c")
    )
    private static let excluded = [GitSnapshotExclusion(path: GitRepositoryPath("a.bin"), reason: .tooLarge(bytes: 11))]
    private static let changes = [
        GitSessionChange(path: GitRepositoryPath("Sources/Login.swift"), kind: .modified),
        GitSessionChange(path: GitRepositoryPath("docs/login.md"), kind: .added),
    ]

    private func started(base: GitWorktreeBase? = base) async throws -> (WorkspaceFixture, WorkspaceViewModel) {
        let status = Factory.status(changes: [Factory.change("m.txt", worktree: .modified)])
        let fixture = WorkspaceFixture(gitResult: .success(status), watcher: FakeFileWatcher(finishesAtOnce: true))
        await fixture.worktrees.script(base: .success(base))
        await fixture.snapshots.setChanges(.success(GitSessionChanges(
            current: GitSnapshot(tree: Self.nowTree, excluded: Self.excluded), changes: Self.changes
        )))
        let workspace = fixture.makeWorkspace(project: Factory.root)
        await workspace.start()
        await workspace.git.waitUntilIdle()
        await workspace.baseChanges.waitUntilIdle()
        return (fixture, workspace)
    }

    private func showingBase(_ workspace: WorkspaceViewModel) async -> BaseChangesViewModel {
        workspace.sessionChanges.select(.base)
        await workspace.baseChanges.waitUntilIdle()
        return workspace.baseChanges
    }

    @Test func aProjectThatIsNotALinkedWorktreeHasNoChoice() async throws {
        let (fixture, workspace) = try await started(base: nil)
        #expect(workspace.baseChanges.base == nil)
        #expect(ChangesFilter.choices(hasSession: false, hasBase: false) == [.all])
        workspace.git.requestRefresh()
        await workspace.git.waitUntilIdle()
        await workspace.baseChanges.waitUntilIdle()
        #expect(await fixture.worktrees.baseReads == 1, "read once; not again while not shown")
        #expect(await fixture.snapshots.changesCallCount == 0)
    }

    @Test func theListComparesTheMergeBasesTreeWithNow() async throws {
        let (fixture, workspace) = try await started()
        #expect(workspace.baseChanges.base == Self.base)
        #expect(ChangesFilter.choices(hasSession: false, hasBase: true) == [.all, .base])
        #expect(await fixture.snapshots.changesCallCount == 0, "nothing is listed until it is shown")
        let base = await showingBase(workspace)
        #expect(base.rows.map(\.repositoryPath) == Self.changes.map(\.path))
        let call = try #require(await fixture.snapshots.changesCalls.last)
        #expect(call.baseline == Self.base.tree && call.folder == Factory.root)
        #expect(base.notices == [.comparedWithBase(branch: "main", shortID: "1a2b3c4"), .filesExcluded(Self.excluded)])
        #expect(!workspace.sessionChanges.showsSession)
    }

    @Test func whileShownEveryRefreshReadsTheBaseAgainAndFollowsIt() async throws {
        let (fixture, workspace) = try await started()
        let base = await showingBase(workspace)
        let reads = await fixture.worktrees.baseReads
        let moved = GitWorktreeBase(branch: "main", mergeBase: Self.mergeBase, tree: FakeGitSnapshotService.tree("d"))
        await fixture.worktrees.script(base: .success(moved))
        workspace.git.requestRefresh()
        await workspace.git.waitUntilIdle()
        await base.waitUntilIdle()
        #expect(await fixture.worktrees.baseReads > reads)
        #expect(base.state.base == moved)
        #expect(await fixture.snapshots.changesCalls.last?.baseline == moved.tree)
    }

    @Test func aBaseThatGoesAwayFallsBackToAllChanges() async throws {
        let (fixture, workspace) = try await started()
        let base = await showingBase(workspace)
        await fixture.worktrees.script(base: .success(nil))
        base.requestRefresh()
        await base.waitUntilIdle()
        #expect(base.base == nil && base.state == .idle)
        #expect(workspace.sessionChanges.filter == .all)
    }

    @Test func noSessionTargetKeepsTheBaseChoice() async throws {
        let (_, workspace) = try await started()
        _ = await showingBase(workspace)
        workspace.sessionChanges.targetChanged()
        #expect(workspace.sessionChanges.filter == .base, "\"Against <base>\" does not need a session")
    }

    @Test func aRowOpensTheSameReadOnlyDiffTab() async throws {
        let (fixture, workspace) = try await started()
        let base = await showingBase(workspace)
        base.userSelected(base.rows[0].rowID)
        #expect(await Poll.until { workspace.editorTabs.activeTab?.diff != nil })
        let diff = try #require(workspace.editorTabs.activeTab?.diff)
        await diff.waitUntilIdle()
        #expect(diff.key.side == .session(SessionDiffTrees(baseline: Self.base.tree, current: Self.nowTree)))
        #expect(diff.chip == nil, "read-only")
        #expect(await fixture.diff.requests.last?.source == .trees(old: Self.base.tree, new: Self.nowTree))
        #expect(workspace.editorTabs.activeTab?.isPreview == true)
        #expect(await fixture.index.calls.isEmpty)
    }

    @Test func aFailedFirstListSaysWhyAndALaterFailureKeepsTheRows() async throws {
        let (fixture, workspace) = try await started()
        await fixture.snapshots.setChanges(.failure(.notARepository))
        let base = await showingBase(workspace)
        guard case .failed = base.state else {
            Issue.record("expected the failed state, got \(base.state)")
            return
        }
        #expect(workspace.errors.message != nil, "the banner says why")
        await fixture.snapshots.setChanges(.success(GitSessionChanges(
            current: GitSnapshot(tree: Self.nowTree), changes: Self.changes
        )))
        base.requestRefresh()
        await base.waitUntilIdle()
        #expect(base.rows.count == 2)
        await fixture.worktrees.script(base: .failure(.notARepository))
        base.requestRefresh()
        await base.waitUntilIdle()
        #expect(base.rows.count == 2, "the last good list stays")
    }

    @Test func aFailedReadWhileHiddenIsNotShown() async throws {
        let status = Factory.status(changes: [])
        let fixture = WorkspaceFixture(gitResult: .success(status), watcher: FakeFileWatcher(finishesAtOnce: true))
        await fixture.worktrees.script(base: .failure(.notARepository))
        let workspace = fixture.makeWorkspace(project: Factory.root)
        await workspace.start()
        await workspace.git.waitUntilIdle()
        await workspace.baseChanges.waitUntilIdle()
        #expect(workspace.baseChanges.base == nil)
        #expect(workspace.errors.message == nil)
    }
}
