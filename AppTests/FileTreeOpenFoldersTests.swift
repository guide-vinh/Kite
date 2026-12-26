import CoreKit
import FileSystemKit
import Foundation
@testable import Kite
import Testing

/// DIRECTWATCH: the tree hears of a change in its root and open folders from the direct watch, whatever the project's
/// file event stream (late, busy or failed) does.
@MainActor
struct FileTreeOpenFoldersTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private let folder = URL(filePath: "/project/a", directoryHint: .isDirectory)
    private let inner = URL(filePath: "/project/a/b", directoryHint: .isDirectory)

    /// A running workspace on fakes: root > a > b.
    private func startedWorkspace(
        _ fixture: WorkspaceFixture, _ folders: FakeFolderWatcher
    ) async -> WorkspaceViewModel {
        await fixture.lister.setChildren([FileNodeFactory.folder("a", in: root)], of: root)
        await fixture.lister.setChildren([FileNodeFactory.folder("b", in: folder)], of: folder)
        let workspace = fixture.makeWorkspace(project: root, folderWatcher: folders)
        workspace.startForLifetime()
        #expect(await Poll.until { workspace.tree.isRootLoaded && workspace.fileIndex.isReady })
        #expect(await Poll.until { folders.watched == ["/project"] })
        return workspace
    }

    private func toggle(_ name: String, in workspace: WorkspaceViewModel) async throws {
        let row = try #require(workspace.tree.rows.first { $0.node.name == name })
        await workspace.tree.toggleExpansion(of: row.node)
    }

    private func names(_ workspace: WorkspaceViewModel) -> [String] {
        workspace.tree.rows.map(\.node.name)
    }

    @Test func aNewFileShowsAlthoughNoFileEventArrives() async {
        let fixture = WorkspaceFixture()
        let folders = FakeFolderWatcher()
        let workspace = await startedWorkspace(fixture, folders)
        await fixture.lister.setChildren([FileNodeFactory.file("new.txt", in: root)], of: root)
        folders.send([root])
        #expect(await Poll.until { names(workspace) == ["new.txt"] })
        #expect(await fixture.fileIndex.events.isEmpty, "only the tree hears of it")
        workspace.close()
    }

    /// The same with the real watcher, lister and git on a real folder.
    @Test func aRealNewFileShowsAlthoughNoFileEventArrives() async throws {
        let loggerFactory = LoggerFactory(subsystem: "kite.tests")
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try repository.write("sub/old.txt")
        let live = LiveWorkspace(
            repository: repository, loggerFactory: loggerFactory, watcher: FakeFileWatcher(),
            folderWatcher: VnodeFolderWatcher(loggerFactory: loggerFactory)
        )
        let workspace = live.workspace
        workspace.startForLifetime()
        defer { workspace.close() }
        #expect(await Poll.until { live.rootNames == ["sub"] && workspace.tree.isGitignoreAvailable })
        try await toggle("sub", in: workspace)

        // Written again until it shows: the folder may not be watched yet when the first one is created.
        var count = 0
        #expect(await Poll.until(timeout: .seconds(20)) {
            count += 1
            try? repository.write("sub/new\(count).txt") // A failed write fails the expectation.
            return names(workspace).contains { $0.hasPrefix("new") }
        })
    }

    @Test func aDirectChangeDoesNotWaitForARunningEvent() async throws {
        let fixture = WorkspaceFixture()
        let folders = FakeFolderWatcher()
        let workspace = await startedWorkspace(fixture, folders)
        try await toggle("a", in: workspace)
        await fixture.lister.hold(only: folder)
        fixture.watcher.send(FileChangeEvent(directories: [folder], gitMetadataChanged: false, requiresRescan: false))
        #expect(await Poll.until { await fixture.lister.heldCount == 1 }, "the event is being applied")

        await fixture.lister.setChildren(
            [FileNodeFactory.folder("a", in: root), FileNodeFactory.file("new.txt", in: root)], of: root
        )
        folders.send([root])
        #expect(await Poll.until { names(workspace).contains("new.txt") })
        #expect(await fixture.lister.heldCount == 1, "the event is still being applied")
        await fixture.lister.release()
        workspace.close()
    }

    /// Changes and events that arrive while a folder is listed directly list it once more, and never discard the
    /// running listing: with a listing slower than the changes the tree would otherwise never show any.
    @Test func changesDuringADirectListingListOnceMore() async {
        let fixture = WorkspaceFixture()
        let folders = FakeFolderWatcher()
        let workspace = await startedWorkspace(fixture, folders)
        await fixture.lister.clearLog()
        await fixture.lister.hold()
        folders.send([root])
        #expect(await Poll.until { await fixture.lister.heldCount == 1 })
        for _ in 0 ..< 3 {
            folders.send([root])
        }
        let event = FileChangeEvent(directories: [root], gitMetadataChanged: false, requiresRescan: false)
        var isApplied = false
        let applying = Task {
            await workspace.tree.handle(event)
            isApplied = true
        }
        #expect(await Poll.until { isApplied }, "the event does not wait for the held listing")
        #expect(await fixture.lister.listCount(of: root) == 1)

        await fixture.lister.setChildren([FileNodeFactory.file("new.txt", in: root)], of: root)
        await fixture.lister.release()
        #expect(await Poll.until { names(workspace) == ["new.txt"] })
        #expect(await Poll.until { await fixture.lister.listCount(of: root) >= 2 })
        await applying.value
        workspace.close()
    }

    @Test func onlyTheRootAndVisibleOpenFoldersAreWatchedUntilClose() async throws {
        let fixture = WorkspaceFixture()
        let folders = FakeFolderWatcher()
        let workspace = await startedWorkspace(fixture, folders)
        try await toggle("a", in: workspace)
        try await toggle("b", in: workspace)
        #expect(await Poll.until { folders.watched == ["/project", "/project/a", "/project/a/b"] })

        try await toggle("a", in: workspace)
        #expect(await Poll.until { folders.watched == ["/project"] }, "b is open inside the closed a: not visible")
        try await toggle("a", in: workspace)
        #expect(await Poll.until { folders.watched == ["/project", "/project/a", "/project/a/b"] })
        #expect(!folders.isEnded)
        workspace.close()
        #expect(await Poll.until { folders.isEnded })
    }

    @Test func theDirectWatchWorksWhileTheFileWatcherFailsAndAfterItsRetry() async {
        let watcher = FakeFileWatcher(failure: .watchFailed(root))
        let fixture = WorkspaceFixture(watcher: watcher)
        let folders = FakeFolderWatcher()
        let workspace = await startedWorkspace(fixture, folders)
        #expect(workspace.errors.watchFailure != nil)
        await fixture.lister.setChildren([FileNodeFactory.file("one.txt", in: root)], of: root)
        folders.send([root])
        #expect(await Poll.until { names(workspace) == ["one.txt"] })

        watcher.setFailure(nil)
        await workspace.retryWatching()?.value
        #expect(workspace.errors.watchFailure == nil)
        await fixture.lister.setChildren([FileNodeFactory.file("two.txt", in: root)], of: root)
        folders.send([root])
        #expect(await Poll.until { names(workspace) == ["two.txt"] })
        workspace.close()
    }
}
