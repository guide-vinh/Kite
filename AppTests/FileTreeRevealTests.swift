import CoreKit
import Foundation
@testable import Kite
import Testing

/// `FileTreeViewModel.reveal(_:)` and `refresh(_:)`: a created or renamed item is shown at once, without an FS event.
/// Tree: `/project` holds folder `a` (with folder `a2`, which holds `x`) and file `c.txt`.
@MainActor
struct FileTreeRevealTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private let lister = FakeDirectoryLister()
    private var folderA: URL {
        root.appending(path: "a", directoryHint: .isDirectory)
    }

    private var folderA2: URL {
        folderA.appending(path: "a2", directoryHint: .isDirectory)
    }

    private func makeTree() async -> FileTreeViewModel {
        await lister.setChildren([
            FileNodeFactory.folder("a", in: root), FileNodeFactory.file("c.txt", in: root),
        ], of: root)
        await lister.setChildren([FileNodeFactory.folder("a2", in: folderA)], of: folderA)
        await lister.setChildren([FileNodeFactory.file("x", in: folderA2)], of: folderA2)
        let tree = FileTreeViewModel(
            root: root, lister: lister, store: FakeSettingsStore(), errors: WorkspaceErrorReporter(),
            logger: WorkspaceFixture.logger
        )
        await tree.loadRoot()
        await lister.clearLog()
        return tree
    }

    private func names(_ tree: FileTreeViewModel) -> [String] {
        tree.rows.map { String(repeating: "-", count: $0.depth) + $0.node.name }
    }

    @Test func revealExpandsAndListsEveryCollapsedAncestor() async {
        let tree = await makeTree()
        await tree.reveal(folderA2.appending(path: "x"))
        #expect(names(tree) == ["a", "-a2", "--x", "c.txt"])
        #expect(tree.isExpanded(folderA))
        #expect(tree.isExpanded(folderA2))
        #expect(await lister.listedPaths.sorted() == ["/project/a", "/project/a/a2"])
    }

    /// Each reveal asks the view to scroll the row into view, a new request even for the same row.
    @Test func revealAsksTheViewToScrollToTheRow() async {
        let tree = await makeTree()
        #expect(tree.revealRequest == nil)
        let target = folderA2.appending(path: "x")
        await tree.reveal(target)
        let first = tree.revealRequest
        #expect(first?.url == target)
        await tree.reveal(target)
        #expect(tree.revealRequest?.url == target)
        #expect(tree.revealRequest != first, "revealing again scrolls again")
    }

    @Test func revealListsALoadedParentAgain() async {
        let tree = await makeTree()
        await lister.setChildren([
            FileNodeFactory.folder("a", in: root), FileNodeFactory.file("c.txt", in: root),
            FileNodeFactory.file("new.txt", in: root),
        ], of: root)
        await tree.reveal(root.appending(path: "new.txt"))
        #expect(names(tree) == ["a", "c.txt", "new.txt"])
        #expect(await lister.listedPaths == ["/project"])
    }

    @Test func revealOutsideTheRootDoesNothing() async {
        let tree = await makeTree()
        await tree.reveal(URL(filePath: "/elsewhere/file.txt"))
        #expect(await lister.listedPaths.isEmpty)
        #expect(names(tree) == ["a", "c.txt"])
    }

    @Test func refreshListsOnlyALoadedFolder() async {
        let tree = await makeTree()
        await tree.refresh(folderA) // Not loaded: nothing to list.
        #expect(await lister.listedPaths.isEmpty)
        await lister.setChildren([FileNodeFactory.folder("a", in: root)], of: root)
        await tree.refresh(root)
        #expect(await lister.listedPaths == ["/project"])
        #expect(names(tree) == ["a"])
    }
}
