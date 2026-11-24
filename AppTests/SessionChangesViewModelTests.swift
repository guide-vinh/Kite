import CoreKit
import Foundation
@testable import Kite
import Testing

/// "This session" in the Changes panel (G2, FR-GIT-23 to FR-GIT-25) over fakes: the target, the filter and its
/// fallback, the notices, read-only rows, refresh coalescing, the session diff tab and Review Session Changes.
@MainActor
struct SessionChangesViewModelTests {
    private typealias Factory = GitStatusFactory
    private static let baselineTree = FakeGitSnapshotService.tree("a")
    private static let nowTree = FakeGitSnapshotService.tree("b")
    /// "a.bin" is left out of the baseline too: it counts once, with now's reason.
    private static let nowExcluded = [
        GitSnapshotExclusion(path: GitRepositoryPath("a.bin"), reason: .tooLarge(bytes: 11)),
        GitSnapshotExclusion(path: GitRepositoryPath("b.bin"), reason: .tooLarge(bytes: 12)),
    ]

    private static let sessionChanges = [
        GitSessionChange(path: GitRepositoryPath("Sources/Agent.swift"), kind: .modified),
        GitSessionChange(path: GitRepositoryPath("new file.txt"), kind: .added),
        GitSessionChange(path: GitRepositoryPath("gone.txt"), kind: .deleted),
        GitSessionChange(
            path: GitRepositoryPath("docs/New.md"), originalPath: GitRepositoryPath("docs/Old.md"), kind: .renamed
        ),
    ]

    private func started(
        gitResult: Result<GitRepositoryStatus, GitError>? = nil
    ) async throws -> (WorkspaceFixture, WorkspaceViewModel) {
        let status = Factory.status(changes: [Factory.change("m.txt", worktree: .modified)])
        let fixture = WorkspaceFixture(
            gitResult: gitResult ?? .success(status), watcher: FakeFileWatcher(finishesAtOnce: true)
        )
        await fixture.snapshots.setChanges(.success(GitSessionChanges(
            current: GitSnapshot(tree: Self.nowTree), changes: Self.sessionChanges
        )))
        let workspace = fixture.makeWorkspace(project: Factory.root)
        await workspace.start()
        await workspace.git.waitUntilIdle()
        await workspace.terminal.activate()
        return (fixture, workspace)
    }

    private static func baseline(
        skipped: [String] = [], afterStart: Bool = false, takenAfter seconds: Int = 0
    ) -> AISessionBaselineState {
        let now = ContinuousClock.now
        return .ready(AISessionBaseline(
            tree: baselineTree, excluded: skipped.map { GitSnapshotExclusion(
                path: GitRepositoryPath($0),
                reason: .vanished
            ) }, folder: Factory.root,
            takenAfterStart: afterStart, startedAt: now, takenAt: now + .seconds(seconds)
        ))
    }

    /// The selected tab gets a baseline, and "This session" is loaded.
    private func reviewing(
        _ workspace: WorkspaceViewModel, baseline: AISessionBaselineState = baseline()
    ) async throws -> SessionChangesViewModel {
        let tab = try #require(workspace.terminal.selectedTab)
        tab.sessionBaseline = baseline
        workspace.reviewSessionChanges()
        await workspace.sessionChanges.waitUntilIdle()
        return workspace.sessionChanges
    }

    // MARK: Target and filter

    @Test func withoutABaselineThereIsNoTargetAndTheCommandSaysWhy() async throws {
        let (_, workspace) = try await started()
        let session = workspace.sessionChanges
        #expect(session.target == nil)
        #expect(session.unavailableReason == .noAISession)
        workspace.reviewSessionChanges()
        #expect(session.filter == .all)
        #expect(!session.showsSession)
        workspace.terminal.selectedTab?.sessionBaseline = .failed(.tooLarge)
        #expect(session.unavailableReason == .tooLarge)
        workspace.terminal.selectedTab?.sessionBaseline = .pending
        #expect(session.unavailableReason == .pending)
    }

    @Test func aFolderThatIsNotARepositoryHasNoTarget() async throws {
        let (_, workspace) = try await started(gitResult: .failure(.notARepository))
        workspace.terminal.selectedTab?.sessionBaseline = nil
        #expect(workspace.sessionChanges.unavailableReason == .notARepository)
    }

    @Test func reviewSessionChangesShowsTheChangesToolWindowOnThisSession() async throws {
        let (fixture, workspace) = try await started()
        workspace.toolWindows.show(.files)
        let session = try await reviewing(workspace)
        #expect(workspace.toolWindows.sidebarTab == .changes)
        #expect(session.filter == .session && session.showsSession)
        #expect(session.unavailableReason == nil)
        #expect(session.rows.map(\.path) == ["Sources/Agent.swift", "new file.txt", "gone.txt", "docs/New.md"])
        #expect(session.rows.map(\.status) == [.modified, .added, .deleted, .renamed])
        #expect(session.rows[3].fileName == "Old.md → New.md")
        let calls = await fixture.snapshots.changesCalls
        #expect(calls.map(\.baseline) == [Self.baselineTree])
        #expect(calls.map(\.folder) == [Factory.root])
    }

    /// The target goes away (its tab closed): the panel falls back to "All changes".
    @Test func theFilterFallsBackWhenTheTargetGoesAway() async throws {
        let (_, workspace) = try await started()
        let session = try await reviewing(workspace)
        let tab = try #require(workspace.terminal.selectedTab)
        workspace.terminal.closeTab(id: tab.id)
        #expect(session.target == nil)
        #expect(!session.showsSession, "hidden at once, before the panel reacts")
        session.targetChanged()
        #expect(session.filter == .all)
        #expect(session.state == .idle)
    }

    @Test func allChangesIsTheDefaultAndReadsNothing() async throws {
        let (fixture, workspace) = try await started()
        workspace.terminal.selectedTab?.sessionBaseline = Self.baseline()
        workspace.sessionChanges.targetChanged()
        await workspace.sessionChanges.waitUntilIdle()
        #expect(workspace.sessionChanges.filter == .all)
        #expect(await fixture.snapshots.changesCallCount == 0)
    }

    // MARK: Notices

    @Test func noticesForLargeFilesALateBaselineAndAnotherSession() async throws {
        let (fixture, workspace) = try await started()
        await fixture.snapshots.setChanges(.success(GitSessionChanges(
            current: GitSnapshot(tree: Self.nowTree, excluded: Self.nowExcluded),
            changes: Self.sessionChanges
        )))
        #expect(workspace.terminal.openTab(workingDirectory: nil))
        let other = try #require(workspace.terminal.selectedTab)
        other.sessionBaseline = Self.baseline(takenAfter: -1)
        let first = try #require(workspace.terminal.tabs.first)
        workspace.terminal.select(id: first.id)
        let session = try await reviewing(
            workspace,
            baseline: Self.baseline(skipped: ["a.bin", "old.bin"], afterStart: true)
        )
        #expect(session.target?.tabID == first.id)
        #expect(session.notices == [
            .filesExcluded(Self.nowExcluded + [
                GitSnapshotExclusion(path: GitRepositoryPath("old.bin"), reason: .vanished),
            ]),
            .takenAfterStart, .otherSession(name: other.displayTitle),
        ])
    }

    @Test func aBaselineInTimeHasNoNotice() async throws {
        let (_, workspace) = try await started()
        let session = try await reviewing(workspace)
        #expect(session.notices.isEmpty)
    }

    @Test func nothingChangedIsAnEmptyList() async throws {
        let (fixture, workspace) = try await started()
        await fixture.snapshots.setChanges(.success(GitSessionChanges(
            current: GitSnapshot(tree: Self.nowTree),
            changes: []
        )))
        let session = try await reviewing(workspace)
        guard case let .loaded(_, rows, _) = session.state else {
            Issue.record("expected a loaded list")
            return
        }
        #expect(rows.isEmpty)
    }

    @Test func aFailedFirstReadShowsTheErrorInPlaceAndInTheBanner() async throws {
        let (fixture, workspace) = try await started()
        await fixture.snapshots.setChanges(.failure(.snapshotStorageFailed))
        let session = try await reviewing(workspace)
        guard case let .failed(_, message) = session.state else {
            Issue.record("expected the error line")
            return
        }
        #expect(message == GitError.snapshotStorageFailed.errorDescription)
        #expect(workspace.errorMessage == message)
    }

    @Test func aLaterFailureKeepsTheRows() async throws {
        let (fixture, workspace) = try await started()
        let session = try await reviewing(workspace)
        await fixture.snapshots.setChanges(.failure(.snapshotStorageFailed))
        session.requestRefresh()
        await session.waitUntilIdle()
        #expect(session.rows.count == Self.sessionChanges.count)
        #expect(workspace.errorMessage == GitError.snapshotStorageFailed.errorDescription)
    }

    // MARK: Refresh

    /// Many triggers while a read runs cause one follow-up read, never one each.
    @Test func refreshesAreCoalesced() async throws {
        let (fixture, workspace) = try await started()
        let session = try await reviewing(workspace)
        await fixture.snapshots.hold()
        session.requestRefresh()
        #expect(await Poll.until { await fixture.snapshots.isWaiting })
        session.requestRefresh()
        session.requestRefresh()
        workspace.git.requestRefresh() // The panel's own refresh asks too.
        await workspace.git.waitUntilIdle()
        await fixture.snapshots.release()
        await session.waitUntilIdle()
        #expect(await fixture.snapshots.changesCallCount == 3, "the first read, the held one, one follow-up")
    }

    // MARK: Rows are read-only; the session diff

    @Test func aClickOpensTheSessionDiffReadOnly() async throws {
        let (fixture, workspace) = try await started()
        let session = try await reviewing(workspace)
        let row = session.rows[0]
        session.userSelected(row.rowID)
        #expect(await Poll.until { workspace.editorTabs.activeTab?.diff != nil })
        let diff = try #require(workspace.editorTabs.activeTab?.diff)
        await diff.waitUntilIdle()
        #expect(diff.key.side == .session(SessionDiffTrees(baseline: Self.baselineTree, current: Self.nowTree)))
        #expect(diff.key.side.isSession)
        #expect(diff.chip == nil, "no stage or unstage chip on a session diff")
        let requests = await fixture.diff.requests
        #expect(requests.last?.source == .trees(old: Self.baselineTree, new: Self.nowTree))
        #expect(requests.last?.path == row.repositoryPath)
        #expect(workspace.editorTabs.activeTab?.isPreview == true)
        // Nothing staged, unstaged or discarded, and the staging list's selection is untouched.
        session.openSelection()
        #expect(await fixture.index.calls.isEmpty)
        #expect(workspace.changes.selection.isEmpty)
    }

    /// A refresh with a new snapshot of now moves the open session tab to it; the row opens the same tab again.
    @Test func theSessionDiffFollowsTheNewSnapshot() async throws {
        let (fixture, workspace) = try await started()
        let session = try await reviewing(workspace)
        session.openPermanently(session.rows[0])
        #expect(await Poll.until { workspace.editorTabs.activeTab?.diff != nil })
        let diff = try #require(workspace.editorTabs.activeTab?.diff)
        let later = FakeGitSnapshotService.tree("c")
        await fixture.snapshots.setChanges(.success(GitSessionChanges(
            current: GitSnapshot(tree: later), changes: Self.sessionChanges
        )))
        session.requestRefresh()
        await session.waitUntilIdle()
        guard case let .session(trees) = diff.key.side else {
            Issue.record("expected a session diff")
            return
        }
        #expect(trees.current == later)
        session.openPermanently(session.rows[0])
        await workspace.lastSelectTask?.value
        #expect(workspace.editorTabs.tabs.count(where: { $0.diff != nil }) == 1)
    }

    /// The status changing does not move a session diff to a staging side.
    @Test func aSessionDiffDoesNotFollowTheStatus() {
        let side = DiffTabSide.session(SessionDiffTrees(baseline: Self.baselineTree, current: Self.nowTree))
        #expect(side.following(available: [.staged, .unstaged]) == side)
        #expect(side.following(available: []) == side)
        #expect(DiffChipAction(side: side) == nil)
    }

    @Test func sessionTreesAreOneTabPerBaseline() {
        let first = SessionDiffTrees(baseline: Self.baselineTree, current: Self.nowTree)
        let later = SessionDiffTrees(baseline: Self.baselineTree, current: FakeGitSnapshotService.tree("c"))
        let other = SessionDiffTrees(baseline: FakeGitSnapshotService.tree("d"), current: Self.nowTree)
        #expect(first == later)
        #expect(first.hashValue == later.hashValue)
        #expect(first != other)
        #expect(later.source == .trees(old: Self.baselineTree, new: FakeGitSnapshotService.tree("c")))
    }
}
