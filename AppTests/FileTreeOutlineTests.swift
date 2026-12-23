import CoreKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// FIXBASICS (BASICS2 bug 3): a double click on a folder row and → open it, ← closes it, ← on a file or a closed folder
/// goes to the folder it is in. Tree: `/project` holds folder `a` and file `c.txt`; `a` holds `a1.txt`.
@MainActor
struct FileTreeOutlineTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private let lister = FakeDirectoryLister()
    private var folderA: URL {
        root.appending(path: "a", directoryHint: .isDirectory)
    }

    private func loadedTree() async -> FileTreeViewModel {
        await lister.setChildren(
            [FileNodeFactory.folder("a", in: root), FileNodeFactory.file("c.txt", in: root)],
            of: root
        )
        await lister.setChildren([FileNodeFactory.file("a1.txt", in: folderA)], of: folderA)
        let tree = FileTreeViewModel(
            root: root, lister: lister, store: FakeSettingsStore(), errors: WorkspaceErrorReporter(),
            logger: WorkspaceFixture.logger
        )
        await tree.loadRoot()
        return tree
    }

    private func names(_ tree: FileTreeViewModel) -> [String] {
        tree.rows.map(\.node.name)
    }

    @Test func aDoubleClickOpensAndClosesAFolder() async {
        let tree = await loadedTree()
        #expect(await tree.toggleFolder(at: folderA))
        #expect(names(tree) == ["a", "a1.txt", "c.txt"])
        #expect(await tree.toggleFolder(at: folderA))
        #expect(names(tree) == ["a", "c.txt"])
    }

    @Test func aDoubleClickOnAFileIsLeftToTheEditor() async {
        let tree = await loadedTree()
        #expect(await !tree.toggleFolder(at: root.appending(path: "c.txt")))
        #expect(names(tree) == ["a", "c.txt"])
    }

    @Test func rightOpensAndLeftClosesAFolder() async {
        let tree = await loadedTree()
        #expect(await tree.moveByArrow(opens: true, at: folderA) == nil)
        #expect(names(tree) == ["a", "a1.txt", "c.txt"])
        #expect(await tree.moveByArrow(opens: true, at: folderA) == nil, "→ on an open folder keeps it open")
        #expect(names(tree) == ["a", "a1.txt", "c.txt"])
        #expect(await tree.moveByArrow(opens: false, at: folderA) == nil)
        #expect(names(tree) == ["a", "c.txt"])
    }

    /// The second key arrives while the folder is still listed, when its row still says closed (hosted gate
    /// 51399235621: a second ⌘↓ closed the folder).
    @Test(arguments: [true, false])
    func aSecondOpeningKeyDuringTheListingKeepsTheFolderOpen(byArrow: Bool) async {
        let tree = await loadedTree()
        let folder = folderA
        func openingKey() async {
            if byArrow {
                #expect(await tree.moveByArrow(opens: true, at: folder) == nil)
            } else {
                #expect(await tree.openRow(at: folder))
            }
        }
        await lister.hold()
        let first = Task { await openingKey() }
        #expect(await Poll.until { await lister.heldCount == 1 })
        #expect(names(tree) == ["a", "c.txt"], "still being listed")
        await openingKey()
        #expect(tree.isExpanded(folder))
        await lister.release()
        await first.value
        #expect(names(tree) == ["a", "a1.txt", "c.txt"])
    }

    @Test func leftOnAFileSelectsItsFolder() async throws {
        let tree = await loadedTree()
        _ = await tree.toggleFolder(at: folderA)
        let parent = try #require(await tree.moveByArrow(opens: false, at: folderA.appending(path: "a1.txt")))
        #expect(parent.standardizedFileURL.path == folderA.standardizedFileURL.path)
        #expect(names(tree) == ["a", "a1.txt", "c.txt"], "the folder stays open")
        #expect(await tree.moveByArrow(opens: false, at: root.appending(path: "c.txt")) == nil, "top level: no row")
    }

    @Test func theArrowsAreTreeKeysInEveryPreset() {
        for preset in KeymapPreset.allCases {
            let keymap = ShortcutRegistry.keymap(for: preset)
            #expect(FileTreeKeyAction.keys(in: keymap).isSuperset(of: [.rightArrow, .leftArrow]))
            #expect(FileTreeKeyAction.action(key: .rightArrow, modifiers: [], keymap: keymap) == .expand)
            #expect(FileTreeKeyAction.action(key: .leftArrow, modifiers: [], keymap: keymap) == .collapse)
            #expect(FileTreeKeyAction.action(key: .leftArrow, modifiers: [.command], keymap: keymap) == nil)
        }
    }
}
