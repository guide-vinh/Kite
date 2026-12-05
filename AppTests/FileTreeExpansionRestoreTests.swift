import CoreKit
import Foundation
@testable import Kite
import Testing

/// STATEFIX: the file tree's expanded folders come back after a relaunch (`FileTreeViewModel+Expansion`), and folders
/// that are gone are dropped from the record. Tree: `/project` holds folders `a` and `b` and file `c.txt`; `a` holds
/// `a1.txt` and folder `a2`; `a2` holds `x`.
@MainActor
struct FileTreeExpansionRestoreTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private let lister = FakeDirectoryLister()
    private let store = FakeSettingsStore()

    private var folderA: URL {
        root.appending(path: "a", directoryHint: .isDirectory)
    }

    private func makeTree() async -> FileTreeViewModel {
        let folderA2 = folderA.appending(path: "a2", directoryHint: .isDirectory)
        await lister.setChildren([
            FileNodeFactory.folder("a", in: root), FileNodeFactory.folder("b", in: root),
            FileNodeFactory.file("c.txt", in: root),
        ], of: root)
        await lister.setChildren(
            [FileNodeFactory.file("a1.txt", in: folderA), FileNodeFactory.folder("a2", in: folderA)], of: folderA
        )
        await lister.setChildren([FileNodeFactory.file("x", in: folderA2)], of: folderA2)
        return FileTreeViewModel(
            root: root, lister: lister, store: store, errors: WorkspaceErrorReporter(), logger: WorkspaceFixture.logger
        )
    }

    private func names(_ tree: FileTreeViewModel) -> [String] {
        tree.rows.map { String(repeating: "-", count: $0.depth) + $0.node.name }
    }

    private func node(_ name: String, in tree: FileTreeViewModel) throws -> FileNode {
        try #require(tree.rows.first { $0.node.name == name }).node
    }

    private var stored: [String]? {
        TreeExpansionRecord.record(for: root, in: store.value(for: AppSettings.treeExpandedFolders))?.folders
    }

    @Test func expandedFoldersComeBackAfterARelaunch() async throws {
        let first = await makeTree()
        await first.loadRoot()
        await first.toggleExpansion(of: try node("a", in: first))
        await first.toggleExpansion(of: try node("a2", in: first))
        #expect(stored == ["a", "a/a2"])

        let second = await makeTree()
        await second.loadRoot()
        #expect(names(second) == ["a", "-a1.txt", "-a2", "--x", "b", "c.txt"])
    }

    @Test func collapsingIsWrittenToo() async throws {
        let tree = await makeTree()
        await tree.loadRoot()
        await tree.toggleExpansion(of: try node("b", in: tree))
        #expect(stored == ["b"])
        await tree.toggleExpansion(of: try node("b", in: tree))
        #expect(stored == nil, "nothing expanded: the project's entry is removed")
    }

    @Test func goneFoldersAreDroppedFromTheRecord() async {
        store.set(
            [TreeExpansionRecord(project: root, folders: ["a", "gone", "a/missing", "../outside", "c.txt", "b/sub"])],
            for: AppSettings.treeExpandedFolders
        )
        let tree = await makeTree()
        await tree.loadRoot()
        #expect(names(tree) == ["a", "-a1.txt", "-a2", "b", "c.txt"])
        #expect(stored == ["a"], "a deleted folder, a file, a path outside and an unlisted child are pruned")
    }

    @Test func aChildOfACollapsedParentIsNotExpandedAlone() async {
        store.set([TreeExpansionRecord(project: root, folders: ["a/a2"])], for: AppSettings.treeExpandedFolders)
        let tree = await makeTree()
        await tree.loadRoot()
        #expect(names(tree) == ["a", "b", "c.txt"])
        #expect(stored == nil)
    }

    @Test func theRecordKeepsParentsFirstAndIsCappedPerProject() {
        let record = TreeExpansionRecord(project: root, folders: ["a/a2", "b", "a"], limit: 2)
        #expect(record.folders == ["a", "b"])
        #expect(record.levels == [["a", "b"]])
    }
}
