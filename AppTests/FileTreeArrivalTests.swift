import CoreKit
import Foundation
@testable import Kite
import Testing

/// A file that arrives while Kite is still reading (TREEFILES A): the event of a folder whose first listing is in
/// flight lists it again, and events that arrive during a slow refresh are applied together.
@MainActor
struct FileTreeArrivalTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private let folder = URL(filePath: "/project/a", directoryHint: .isDirectory)

    private func event(_ folders: URL..., rescan: Bool = false) -> FileChangeEvent {
        FileChangeEvent(directories: Set(folders), gitMetadataChanged: false, requiresRescan: rescan)
    }

    /// `a` was read (only `old.txt`), its ignore check still runs, then `new.txt` arrives.
    @Test(arguments: [false, true])
    func aFileArrivingWhileItsFolderOpensShows(rescan: Bool) async throws {
        let lister = FakeDirectoryLister()
        let checker = GatedIgnoreChecker()
        await lister.setChildren([FileNodeFactory.folder("a", in: root)], of: root)
        await lister.setChildren([FileNodeFactory.file("old.txt", in: folder)], of: folder)
        let tree = FileTreeViewModel(
            root: root, lister: lister, store: FakeSettingsStore(), errors: WorkspaceErrorReporter(),
            logger: WorkspaceFixture.logger
        )
        await tree.setRepository(TreeRepositoryContext(root: root, ignoreChecker: checker))
        await tree.loadRoot()
        let node = try #require(tree.rows.first).node
        await checker.startGating()

        let opening = Task { await tree.toggleExpansion(of: node) }
        let firstCheck = await checker.nextStarted()
        await lister.setChildren(
            [FileNodeFactory.file("new.txt", in: folder), FileNodeFactory.file("old.txt", in: folder)], of: folder
        )
        let applying = Task { await tree.handle(rescan ? event(rescan: true) : event(folder)) }
        let isListedAgain = await Poll.until { await lister.listCount(of: folder) == 2 }
        #expect(isListedAgain, "the opening folder is listed again")
        await checker.release(firstCheck)
        for _ in 0 ..< (rescan ? 1 : 0) + (isListedAgain ? 1 : 0) { // The root's check and the folder's second one.
            await checker.release(checker.nextStarted())
        }
        await applying.value
        await opening.value
        #expect(tree.rows.map(\.node.name) == ["a", "new.txt", "old.txt"])
    }

    /// Five events while a refresh is held: one more refresh, not five.
    @Test func eventsDuringASlowRefreshAreAppliedTogether() async {
        let fixture = WorkspaceFixture()
        let workspace = fixture.makeWorkspace(project: root)
        await workspace.tree.loadRoot()
        let (events, continuation) = AsyncStream.makeStream(of: FileChangeEvent.self)
        let consuming = Task { await workspace.consume(events) }
        await fixture.lister.clearLog()
        await fixture.lister.hold()
        continuation.yield(event(root))
        #expect(await Poll.until { await fixture.lister.heldCount == 1 })

        for _ in 0 ..< 5 {
            continuation.yield(event(root))
        }
        continuation.finish()
        await fixture.lister.release()
        await consuming.value
        let listed = await fixture.lister.listCount(of: root)
        #expect((2 ... 3).contains(listed), "listed \(listed) times")
    }

    @Test func mergedEventsKeepEveryFolderAndFlag() {
        let first = event(root)
        let second = FileChangeEvent(directories: [folder], gitMetadataChanged: true, requiresRescan: false)
        #expect(first.merged(with: second) == FileChangeEvent(
            directories: [root, folder], gitMetadataChanged: true, requiresRescan: false
        ))
        #expect(first.merged(with: event(rescan: true)).requiresRescan)
    }
}
