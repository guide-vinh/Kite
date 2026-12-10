import CoreKit
import Foundation
@testable import Kite
import Testing

@MainActor
struct WorkspaceViewModelTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private var readme: URL {
        root.appending(path: "README.md")
    }

    private func prepare(_ fixture: WorkspaceFixture) async {
        await fixture.lister.setChildren([
            FileNodeFactory.folder("src", in: root),
            FileNodeFactory.file("README.md", in: root),
        ], of: root)
    }

    /// Starts the workspace and waits until the root is listed and git has settled in a non-loading state.
    private func started(_ workspace: WorkspaceViewModel) async -> Task<Void, Never> {
        let task = Task { await workspace.start() }
        #expect(await Poll.until { workspace.tree.isRootLoaded })
        return task
    }

    @Test func gitShowsLoadingWhileTheEnvironmentLoadsAndTheTreeDoesNotWait() async {
        let fixture = WorkspaceFixture(gitResult: .success(GitStatusFactory.status(root: root)))
        await prepare(fixture)
        await fixture.provider.hold()
        let workspace = fixture.makeWorkspace(project: root)
        let task = await started(workspace)
        defer { task.cancel() }
        #expect(workspace.tree.rows.map(\.node.name) == ["src", "README.md"])
        #expect(workspace.git.state == .waitingForEnvironment)
        #expect(await fixture.git.callCount == 0)
        await fixture.provider.release()
        let expected = GitPanelState.ready(GitStatusPresentation(status: GitStatusFactory.status(root: root)))
        #expect(await Poll.until { workspace.git.state == expected })
        #expect(await fixture.provider.callCount == 1)
    }

    /// GITSTATUSHANG (run 48370252916): the Quick Open index, a restored diff tab or an AI tab's session baseline can
    /// resolve the git services before the workspace's run connects the panel; the panel still reads the status
    /// instead of staying on "Reading git status…".
    @Test func gitPanelIsAttachedWhenAnotherCallerResolvedTheServicesFirst() async {
        let fixture = WorkspaceFixture(gitResult: .success(GitStatusFactory.status(root: root)))
        await prepare(fixture)
        let workspace = fixture.makeWorkspace(project: root)
        #expect(await workspace.resolveGitServices() != nil)
        #expect(workspace.git.state == .waitingForEnvironment)
        let task = await started(workspace)
        defer { task.cancel() }
        let expected = GitPanelState.ready(GitStatusPresentation(status: GitStatusFactory.status(root: root)))
        #expect(await Poll.until { workspace.git.state == expected })
    }

    @Test func nonRepositoryDisablesGitignoreAndNeverCallsTheChecker() async {
        let fixture = WorkspaceFixture(gitResult: .failure(.notARepository))
        await prepare(fixture)
        let workspace = fixture.makeWorkspace(project: root)
        let task = await started(workspace)
        defer { task.cancel() }
        #expect(await Poll.until { workspace.git.state == .notARepository })
        #expect(!workspace.tree.isGitignoreAvailable)
        #expect(await fixture.ignore.callCount == 0)
        #expect(workspace.errorMessage == nil)
    }

    @Test func repositoryRootEnablesGitignoreFiltering() async {
        let fixture = WorkspaceFixture(gitResult: .success(GitStatusFactory.status(root: root)))
        await prepare(fixture)
        await fixture.ignore.setIgnored([readme])
        await fixture.git.hold() // The repository context arrives only after the root is loaded.
        let workspace = fixture.makeWorkspace(project: root)
        let task = await started(workspace)
        defer { task.cancel() }
        #expect(workspace.tree.rows.map(\.node.name) == ["src", "README.md"])
        await fixture.git.release()
        #expect(await Poll.until { workspace.tree.isGitignoreAvailable })
        await workspace.git.waitUntilIdle()
        #expect(await fixture.ignore.callCount == 1)
        #expect(workspace.tree.rows.map(\.node.name) == ["src"])
    }

    @Test func fileEventRefreshesGitAndOnlyTheAffectedLoadedFolder() async {
        let fixture = WorkspaceFixture(gitResult: .success(GitStatusFactory.status(root: root)))
        await prepare(fixture)
        await fixture.git.hold() // The repository context arrives only after the root is loaded.
        let workspace = fixture.makeWorkspace(project: root)
        let task = await started(workspace)
        defer { task.cancel() }
        #expect(!workspace.tree.isGitignoreAvailable)
        await fixture.git.release()
        #expect(await Poll.until { workspace.tree.isGitignoreAvailable })
        await workspace.git.waitUntilIdle()
        #expect(await fixture.lister.listCount(of: root) == 2) // open, then re-filter for the new context
        let gitCalls = await fixture.git.callCount
        await fixture.lister.clearLog()
        fixture.watcher.send(FileChangeEvent(
            directories: [root.appending(path: "src", directoryHint: .isDirectory), root],
            gitMetadataChanged: false,
            requiresRescan: false
        ))
        #expect(await Poll.until { await fixture.lister.listedPaths == ["/project"] })
        #expect(await Poll.until { await fixture.git.callCount == gitCalls + 1 })
        #expect(fixture.watcher.roots == [root])
    }

    /// The ordering behind the old flaky failure: the repository context arrives while the root's first listing is
    /// in flight. That listing is listed again with the context (not only filtered by luck), and only once more.
    @Test func repositoryContextArrivingDuringTheRootListingListsTheRootAgain() async {
        let fixture = WorkspaceFixture(gitResult: .success(GitStatusFactory.status(root: root)))
        await prepare(fixture)
        await fixture.ignore.setIgnored([readme])
        await fixture.lister.hold()
        let workspace = fixture.makeWorkspace(project: root)
        let task = Task { await workspace.start() }
        defer { task.cancel() }
        #expect(await Poll.until { await fixture.lister.heldCount > 0 }, "the root's first listing is in flight")
        #expect(await Poll.until { workspace.tree.isGitignoreAvailable }, "the context arrived meanwhile")
        await fixture.lister.release()
        await workspace.git.waitUntilIdle()
        #expect(await fixture.lister.listCount(of: root) == 2) // open, then listed again for the new context
        #expect(workspace.tree.isRootLoaded)
        #expect(workspace.tree.rows.map(\.node.name) == ["src"])
    }

    @Test func watcherFailureGoesToTheBannerAndTheTreeStillLoads() async {
        let fixture = WorkspaceFixture(watcher: FakeFileWatcher(failure: .watchFailed(root)))
        await prepare(fixture)
        let workspace = fixture.makeWorkspace(project: root)
        let task = await started(workspace)
        defer { task.cancel() }
        #expect(workspace.errorMessage == WatchFailure(root: root, error: .watchFailed(root)).message())
        #expect(workspace.errors.watchFailure == WatchFailure(root: root, error: .watchFailed(root)))
        #expect(workspace.tree.rows.count == 2)
        workspace.dismissError()
        #expect(workspace.errorMessage == nil)
    }

    @Test func selectingAFileShowsItsDetails() async throws {
        let modified = Date(timeIntervalSince1970: 1_700_000_000)
        let info = FileInfo(url: readme, isDirectory: false, size: 2048, modificationDate: modified)
        let fixture = WorkspaceFixture(fileInfo: FakeFileInfoProvider(infos: [readme: info]))
        let workspace = fixture.makeWorkspace(project: root)
        await workspace.select(readme).value
        #expect(workspace.selection == readme)
        guard case let .item(detail) = workspace.detail.content else {
            Issue.record("Expected file details, got \(workspace.detail.content)")
            return
        }
        #expect(detail == FileDetail(info: info))
        #expect(detail.name == "README.md")
        #expect(detail.path == "/project/README.md")
        #expect(try #require(detail.size).contains("2"))
        #expect(detail.modified != nil)
        // Editor tabs (brief 18): the file opened in a tab (a binary notice here); a cleared selection keeps the
        // active tab and its details.
        await workspace.select(nil).value
        #expect(workspace.editorTabs.activeTab?.url == readme)
        #expect(workspace.detail.content == .item(FileDetail(info: info)))
    }

    @Test func unreadableSelectionGoesToTheBanner() async {
        let fixture = WorkspaceFixture()
        let workspace = fixture.makeWorkspace(project: root)
        await workspace.select(readme).value
        #expect(workspace.detail.content == .none)
        #expect(workspace.errorMessage == FileInfoError.unreadable(path: "/project/README.md").errorDescription)
    }

    @Test func changedFileCountFeedsTheNavigatorBadge() async {
        let changes = [
            GitStatusFactory.change("a", kind: .untracked),
            GitStatusFactory.change("b", worktree: .modified),
        ]
        let fixture = WorkspaceFixture(gitResult: .success(GitStatusFactory.status(changes: changes, root: root)))
        let workspace = fixture.makeWorkspace(project: root)
        #expect(workspace.git.changedFileCount == 0)
        let task = await started(workspace)
        defer { task.cancel() }
        #expect(await Poll.until { workspace.git.changedFileCount == 2 })
    }

    @Test func branchLineIsEmptyUntilTheStatusIsReadThenShowsTheBranch() async {
        let status = GitStatusFactory.status(aheadBehind: GitAheadBehind(ahead: 2, behind: 1), root: root)
        let fixture = WorkspaceFixture(gitResult: .success(status))
        let workspace = fixture.makeWorkspace(project: root)
        #expect(workspace.branchLine == nil)
        let task = await started(workspace)
        defer { task.cancel() }
        #expect(await Poll.until { workspace.branchLine != nil })
        #expect(workspace.branchLine == SidebarBranchLine(state: workspace.git.state))
        #expect(workspace.branchLine?.title == "main")
        #expect(workspace.branchLine?.isAccented == true)
        #expect(workspace.branchLine?.isInteractive == true)
        #expect(workspace.branchLine?.counts != nil)
    }

    @Test func branchLineSaysNotARepositoryOutsideARepository() async {
        let fixture = WorkspaceFixture(gitResult: .failure(.notARepository))
        let workspace = fixture.makeWorkspace(project: root)
        let task = await started(workspace)
        defer { task.cancel() }
        #expect(await Poll.until { workspace.git.state == .notARepository })
        #expect(workspace.branchLine?.isInteractive == false)
        #expect(workspace.branchLine?.symbolName == SymbolName.branchLineNotARepository)
    }

    /// UX2-30: the line follows the view's language, not the system's ("Not a git repository" stayed English in VI).
    @Test func branchLineFollowsTheViewsLanguage() async {
        let fixture = WorkspaceFixture(gitResult: .failure(.notARepository))
        let workspace = fixture.makeWorkspace(project: root)
        let task = await started(workspace)
        defer { task.cancel() }
        #expect(await Poll.until { workspace.git.state == .notARepository })
        #expect(workspace.branchLine(locale: Locale(identifier: "vi"))?.title == "Không phải kho git")
        #expect(workspace.branchLine(locale: Locale(identifier: "en"))?.title == "Not a git repository")
    }

    // MARK: Restart after the window closes and reopens

    /// Waits until a restarted run has listed the root again and read git again, so later counts are stable.
    private func waitForRestartLoad(_ fixture: WorkspaceFixture, rootListings: Int, gitCalls: Int) async {
        #expect(await Poll.until { await fixture.lister.listCount(of: root) > rootListings })
        #expect(await Poll.until { await fixture.git.callCount > gitCalls })
    }

    @Test func startAgainAfterTheViewTaskEndsWatchesAgainAndAppliesEvents() async {
        let fixture = WorkspaceFixture(gitResult: .success(GitStatusFactory.status(root: root)))
        await prepare(fixture)
        let workspace = fixture.makeWorkspace(project: root)
        let first = await started(workspace)
        #expect(await Poll.until { workspace.tree.isGitignoreAvailable })
        await workspace.git.waitUntilIdle()
        first.cancel()
        await first.value
        #expect(await Poll.until { fixture.watcher.terminatedCount == 1 }, "the first stream must end")
        let rootListings = await fixture.lister.listCount(of: root)
        let gitCallsBeforeRestart = await fixture.git.callCount

        let second = Task { await workspace.start() }
        defer { second.cancel() }
        #expect(await Poll.until { fixture.watcher.roots.count == 2 }, "the watcher must be asked again")
        await waitForRestartLoad(fixture, rootListings: rootListings, gitCalls: gitCallsBeforeRestart)
        await workspace.git.waitUntilIdle()
        let gitCalls = await fixture.git.callCount
        await fixture.lister.clearLog()
        fixture.watcher.send(FileChangeEvent(directories: [root], gitMetadataChanged: false, requiresRescan: false))
        #expect(await Poll.until { await fixture.lister.listedPaths == ["/project"] })
        #expect(await Poll.until { await fixture.git.callCount == gitCalls + 1 })
        #expect(fixture.watcher.terminatedCount == 1)
        #expect(await fixture.provider.callCount == 1, "git is connected once, not again on restart")
    }

    @Test func secondStartDuringARunReturnsAtOnce() async {
        let fixture = WorkspaceFixture(gitResult: .success(GitStatusFactory.status(root: root)))
        await prepare(fixture)
        let workspace = fixture.makeWorkspace(project: root)
        let first = await started(workspace)
        defer { first.cancel() }
        await Task { await workspace.start() }.value
        #expect(fixture.watcher.roots == [root])
        #expect(fixture.watcher.terminatedCount == 0)
    }
}
