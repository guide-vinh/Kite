import CoreKit
import Foundation
@testable import Kite
import Testing

/// A workspace's background work runs once for its lifetime when a project window owns it (brief 42 Peer 4,
/// `startForLifetime()`): the view's `start()` then does nothing, the watcher keeps feeding the tree while the project
/// is not shown, and `close()` ends it.
@MainActor
struct WorkspaceLifetimeTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)

    private func ready(_ fixture: WorkspaceFixture) async -> WorkspaceViewModel {
        await fixture.lister.setChildren([FileNodeFactory.folder("src", in: root)], of: root)
        let workspace = fixture.makeWorkspace(project: root)
        workspace.startForLifetime()
        #expect(await Poll.until { workspace.tree.isRootLoaded })
        #expect(await Poll.until { workspace.fileIndex.isReady })
        await workspace.git.waitUntilIdle()
        return workspace
    }

    private func event(_ directory: URL) -> FileChangeEvent {
        FileChangeEvent(directories: [directory], gitMetadataChanged: false, requiresRescan: false)
    }

    @Test func viewStartsWhileTheWindowOwnsTheWorkRestartNothing() async {
        let fixture = WorkspaceFixture(gitResult: .failure(.notARepository))
        let workspace = await ready(fixture)
        let listings = await fixture.lister.listCount(of: root)

        for _ in 0 ..< 2 { // Two view appearances (a switch away and back), each cancelled as its view goes.
            let appearance = Task { await workspace.start() }
            await appearance.value // Returns at once: the window owns the work.
        }
        workspace.startForLifetime() // A second claim does nothing either.

        #expect(fixture.watcher.roots == [root], "one stream for the workspace's lifetime")
        #expect(fixture.watcher.terminatedCount == 0)
        #expect(await fixture.lister.listCount(of: root) == listings, "the root is not listed again")
        #expect(await fixture.fileIndex.rebuildRoots == [root], "the index is built once")
        await fixture.lister.clearLog()
        fixture.watcher.send(event(root), to: root)
        #expect(await Poll.until { await fixture.lister.listedPaths == ["/project"] }, "events still reach the tree")
        #expect(await Poll.until { await fixture.fileIndex.events.count == 1 }, "and the index")
        workspace.close()
    }

    @Test func closeEndsTheWorkAndALaterStartDoesNotRestartIt() async {
        let fixture = WorkspaceFixture(gitResult: .failure(.notARepository))
        let workspace = await ready(fixture)
        workspace.close()
        #expect(await Poll.until { fixture.watcher.terminatedCount == 1 }, "the watcher stream ends")
        await Task { await workspace.start() }.value
        workspace.startForLifetime()
        #expect(fixture.watcher.roots == [root], "a closed workspace starts nothing again")
    }
}
