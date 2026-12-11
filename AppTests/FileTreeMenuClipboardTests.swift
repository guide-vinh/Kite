import CoreKit
import Foundation
@testable import Kite
import Testing

/// The row menu's Copy, Paste and Duplicate (TREEMENU) do what ⌘C, ⌘V and ⌘D do (FR-TREE-27), on the right-clicked
/// row, and Paste is enabled only while the clipboard holds files. Over fakes; tree: `/project` holds folder `src`
/// (with `main.swift`) and `README.md`.
@MainActor
struct FileTreeMenuClipboardTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private var src: URL {
        root.appending(path: "src", directoryHint: .isDirectory)
    }

    private var readme: URL {
        root.appending(path: "README.md", directoryHint: .notDirectory)
    }

    private func start(_ fixture: WorkspaceFixture) async -> (WorkspaceViewModel, Task<Void, Never>) {
        await fixture.lister.setChildren([
            FileNodeFactory.folder("src", in: root),
            FileNodeFactory.file("README.md", in: root),
        ], of: root)
        await fixture.lister.setChildren([FileNodeFactory.file("main.swift", in: src)], of: src)
        let workspace = fixture.makeWorkspace(project: root)
        let task = Task { await workspace.start() }
        #expect(await Poll.until { workspace.tree.isRootLoaded })
        return (workspace, task)
    }

    private func rowMenu(_ name: String, in workspace: WorkspaceViewModel) throws -> FileContextMenu {
        let row = try #require(workspace.tree.rows.first { $0.node.name == name })
        return workspace.actions.menu(for: .treeItem(row.node))
    }

    @Test func pasteIsEnabledOnlyWhileTheClipboardHoldsFiles() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        fixture.pasteboard.write("just text")
        #expect(try !rowMenu("src", in: workspace).isEnabled(.paste))
        #expect(!workspace.actions.menu(for: .treeBackground).isEnabled(.paste))
        fixture.pasteboard.files = [readme]
        #expect(try rowMenu("src", in: workspace).isEnabled(.paste))
        #expect(workspace.actions.menu(for: .treeBackground).isEnabled(.paste))
    }

    @Test func menuCopyPutsTheRowOnTheClipboardAsTheKeyDoes() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        let menu = try rowMenu("README.md", in: workspace)
        workspace.actions.perform(.copy, from: menu)
        #expect(fixture.pasteboard.fileURLs() == [readme])
        workspace.actions.perform(.copy, from: workspace.actions.menu(for: .treeBackground))
        #expect(fixture.pasteboard.fileURLs() == [readme], "the project root is never copied")
    }

    @Test func menuPasteCopiesIntoTheFolderOrTheFilesFolderAsTheKeyDoes() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        fixture.pasteboard.files = [readme]
        try workspace.actions.perform(.paste, from: rowMenu("src", in: workspace))
        #expect(await Poll.until { await fixture.importer.calls.count == 1 })
        try workspace.actions.perform(.paste, from: rowMenu("README.md", in: workspace))
        #expect(await Poll.until { await fixture.importer.calls.count == 2 })
        #expect(await fixture.importer.calls == [
            FakeFileImporter.Call(name: "README.md", folder: src, policy: .refuse),
            FakeFileImporter.Call(
                name: "README.md", folder: root, policy: .duplicate(word: FileTreeActionsViewModel.copyWord)
            ),
        ])
    }

    @Test func menuDuplicateCopiesTheRowBesideItselfAsTheKeyDoes() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        try workspace.actions.perform(.duplicate, from: rowMenu("README.md", in: workspace))
        #expect(await Poll.until { await fixture.importer.calls.count == 1 })
        #expect(await fixture.importer.calls == [
            FakeFileImporter.Call(
                name: "README.md", folder: root, policy: .duplicate(word: FileTreeActionsViewModel.copyWord)
            ),
        ])
    }
}
