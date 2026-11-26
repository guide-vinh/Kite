import CoreKit
import Foundation
@testable import Kite
import Testing

/// The watcher failure banner (FR-TREE-10, brief 43 A5): the path as people read it (no trailing slash, `~` for the
/// home folder, the formatter of `Project.displayPath`), English and Vietnamese, and Retry against a fake watcher:
/// a failure keeps the banner, a success removes it and applies the new stream's events.
@MainActor
struct WatchFailureRetryTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private static let home = URL(filePath: "/Users/sample", directoryHint: .isDirectory)
    private static let vietnamese = Locale(identifier: "vi")

    private func failure(_ url: URL) -> WatchFailure {
        WatchFailure(root: url, error: .watchFailed(url))
    }

    // MARK: Path

    @Test func pathHasNoTrailingSlashAndATildeForTheHomeFolder() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let inHome = Self.home.appending(path: "Developer/Kite", directoryHint: .isDirectory)
        #expect(inHome.path(percentEncoded: false).hasSuffix("/"))
        let text = failure(inHome).message(home: Self.home, bundle: english, locale: Locale(identifier: "en"))
        #expect(text == "Changes in “~/Developer/Kite” can’t be watched.")
    }

    @Test func pathOutsideTheHomeFolderIsShownWhole() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let outside = URL(filePath: "/Developer/Kite", directoryHint: .isDirectory)
        let text = failure(outside).message(home: Self.home, bundle: english, locale: Locale(identifier: "en"))
        #expect(text == "Changes in “/Developer/Kite” can’t be watched.")
    }

    /// The same formatter as the rest of the app's project paths (no second one).
    @Test func pathIsTheProjectsDisplayPath() {
        let inHome = Self.home.appending(path: "Code/maple-web", directoryHint: .isDirectory)
        let shown = Project(url: inHome).displayPath(home: Self.home)
        #expect(failure(inHome).message(home: Self.home).contains("“\(shown)”"))
    }

    @Test func messageAndRetryAreVietnamese() throws {
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        let inHome = Self.home.appending(path: "Developer/Kite", directoryHint: .isDirectory)
        let text = failure(inHome).message(home: Self.home, bundle: vietnamese, locale: Self.vietnamese)
        #expect(text == "Không thể theo dõi thay đổi trong “~/Developer/Kite”.")
        #expect(WatchFailure.retryTitle(bundle: vietnamese, locale: Self.vietnamese) == "Thử lại")
        let english = try LocalizationBundle.bundle(for: "en")
        #expect(WatchFailure.retryTitle(bundle: english, locale: Locale(identifier: "en")) == "Retry")
    }

    /// A folder that is gone is not "can't be watched": the file system's own message.
    @Test func aMissingFolderKeepsTheFileSystemMessage() {
        let gone = WatchFailure(root: root, error: .notFound(root))
        #expect(gone.message() == FileSystemError.notFound(root).errorDescription)
    }

    // MARK: Retry

    private struct Started {
        let fixture: WorkspaceFixture
        let workspace: WorkspaceViewModel
        let task: Task<Void, Never>
    }

    /// A workspace whose watcher failed at start (the tree still loaded).
    private func started(_ watcher: FakeFileWatcher) async -> Started {
        let fixture = WorkspaceFixture(watcher: watcher)
        await fixture.lister.setChildren([FileNodeFactory.file("README.md", in: root)], of: root)
        let workspace = fixture.makeWorkspace(project: root)
        let task = Task { await workspace.start() }
        #expect(await Poll.until { workspace.tree.isRootLoaded })
        return Started(fixture: fixture, workspace: workspace, task: task)
    }

    private func failedWorkspace(_ watcher: FakeFileWatcher) async -> (WorkspaceViewModel, Task<Void, Never>) {
        let started = await started(watcher)
        return (started.workspace, started.task)
    }

    @Test func retryThatFailsAgainKeepsTheBanner() async {
        let watcher = FakeFileWatcher(failure: .watchFailed(root))
        let (workspace, task) = await failedWorkspace(watcher)
        defer { task.cancel() }
        #expect(workspace.errors.watchFailure == failure(root))
        #expect(await workspace.retryWatching() == nil)
        #expect(watcher.startAttempts == 2)
        #expect(workspace.errors.watchFailure == failure(root))
        #expect(workspace.errorMessage == failure(root).message())
    }

    @Test func retryThatWorksRemovesTheBannerAndAppliesEvents() async throws {
        let watcher = FakeFileWatcher(failure: .watchFailed(root))
        let started = await started(watcher)
        let workspace = started.workspace
        defer { started.task.cancel() }
        watcher.setFailure(nil)
        let catchUp = try #require(await workspace.retryWatching())
        await catchUp.value
        #expect(workspace.errors.watchFailure == nil)
        #expect(workspace.errorMessage == nil)
        #expect(watcher.roots == [root])
        let lister = started.fixture.lister
        let listed = await lister.listCount(of: root)
        watcher.send(FileChangeEvent(directories: [root], gitMetadataChanged: false, requiresRescan: false))
        #expect(await Poll.until { await lister.listCount(of: root) > listed }, "the new stream's event lists the root")
        workspace.close()
        #expect(await Poll.until { watcher.terminatedCount == 1 }, "close() ends the retried stream")
    }

    /// Brief 43 Peer 5 item 6: a file created while nothing watched shows in the tree right after a Retry that works
    /// (the catch-up lists the loaded folders again), without waiting for the next file system event.
    @Test func retryThatWorksListsTheTreeAgain() async throws {
        let watcher = FakeFileWatcher(failure: .watchFailed(root))
        let started = await started(watcher)
        let workspace = started.workspace
        defer { started.task.cancel() }
        let lister = started.fixture.lister
        let created = FileNodeFactory.file("CHANGELOG.md", in: root)
        await lister.setChildren([FileNodeFactory.file("README.md", in: root), created], of: root)
        #expect(!workspace.tree.rows.contains { $0.node.url == created.url }, "not listed while nothing watched")
        let listed = await lister.listCount(of: root)
        watcher.setFailure(nil)
        let catchUp = try #require(await workspace.retryWatching())
        await catchUp.value
        #expect(await lister.listCount(of: root) > listed)
        #expect(workspace.tree.rows.contains { $0.node.url == created.url }, "the catch-up lists the root again")
        workspace.close()
    }

    /// A Retry that fails again lists nothing (the banner stays; see `retryThatFailsAgainKeepsTheBanner`).
    @Test func retryThatFailsDoesNotListTheTree() async {
        let watcher = FakeFileWatcher(failure: .watchFailed(root))
        let started = await started(watcher)
        defer { started.task.cancel() }
        let lister = started.fixture.lister
        let listed = await lister.listCount(of: root)
        #expect(await started.workspace.retryWatching() == nil)
        #expect(await lister.listCount(of: root) == listed)
    }

    /// A later, unrelated error is not cleared by the watcher coming back.
    @Test func retryThatWorksKeepsALaterError() async {
        let watcher = FakeFileWatcher(failure: .watchFailed(root))
        let (workspace, task) = await failedWorkspace(watcher)
        defer { task.cancel() }
        workspace.errors.report(FileSystemError.permissionDenied(root))
        watcher.setFailure(nil)
        await workspace.retryWatching()
        #expect(workspace.errorMessage == FileSystemError.permissionDenied(root).errorDescription)
        workspace.close()
    }

    /// The banner text follows the view's language (the Vietnamese render showed English before, brief 43 A4).
    @Test func bannerMessageFollowsTheViewsLanguage() async throws {
        let watcher = FakeFileWatcher(failure: .watchFailed(root))
        let (workspace, task) = await failedWorkspace(watcher)
        defer { task.cancel() }
        let vietnamese = try #require(
            workspace.bannerMessage(bundle: LocalizedBundle.bundle(for: Self.vietnamese), locale: Self.vietnamese)
        )
        #expect(vietnamese.hasPrefix("Không thể theo dõi thay đổi"))
        #expect(!vietnamese.contains("can’t be watched"))
    }
}
