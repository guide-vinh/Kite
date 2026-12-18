import CoreKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// Finder's Copy, Paste and Duplicate on a tree row and Undo of a rename (BASICS3 F16 to F18), over fakes. Tree:
/// `/project` holds folder `src` (with `main.swift`) and `README.md`.
@MainActor
struct FileTreeActionsClipboardTests {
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

    @Test func commandDDuplicatesTheSelectedRowInItsOwnFolder() async {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        #expect(workspace.actions.duplicateSelection() == nil, "no selection: nothing to duplicate")
        await workspace.select(readme).value
        await workspace.actions.duplicateSelection()?.value
        let word = FileTreeActionsViewModel.copyWord
        #expect(await fixture.importer.calls == [
            FakeFileImporter.Call(name: "README.md", folder: root, policy: .duplicate(word: word)),
        ])
        for preset in [KeymapPreset.kiteClassic, .jetBrains] {
            let keymap = ShortcutRegistry.keymap(for: preset)
            #expect(FileTreeKeyAction.action(key: "d", modifiers: [.command], keymap: keymap) == .duplicate)
        }
    }

    @Test func copyPutsTheRowOnTheClipboardAndPasteCopiesIntoTheSelectedFolder() async {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        await workspace.select(readme).value
        workspace.actions.copySelection()
        #expect(fixture.pasteboard.fileURLs() == [readme])
        await workspace.select(src).value
        await workspace.actions.paste()?.value
        await workspace.select(readme).value
        await workspace.actions.paste()?.value // Into README's own folder: a copy name, as in Finder.
        #expect(await fixture.importer.calls == [
            FakeFileImporter.Call(name: "README.md", folder: src, policy: .refuse),
            FakeFileImporter.Call(
                name: "README.md", folder: root, policy: .duplicate(word: FileTreeActionsViewModel.copyWord)
            ),
        ])
    }

    /// ⌘V is a tree key too: the Edit menu's Paste looks only at the general pasteboard, so in the live-check copy
    /// (named pasteboard) it is off and the key reaches the list, which pastes (FLAKE0120, K08 failed on every Debug
    /// run).
    @Test func commandVIsATreeKeyInEveryPreset() {
        for preset in [KeymapPreset.kiteClassic, .jetBrains] {
            let keymap = ShortcutRegistry.keymap(for: preset)
            #expect(FileTreeKeyAction.action(key: "v", modifiers: [.command], keymap: keymap) == .paste)
            #expect(FileTreeKeyAction.action(key: "v", modifiers: [], keymap: keymap) == nil, "v alone type-selects")
            #expect(FileTreeKeyAction.keys(in: keymap).contains("v"))
        }
    }

    @Test func pasteWithoutFilesOnTheClipboardDoesNothing() async {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        fixture.pasteboard.write("just text")
        #expect(workspace.actions.paste() == nil)
        #expect(await fixture.importer.calls.isEmpty)
    }

    /// A Release build's ⌘C leaves the row on the general pasteboard twice (its own write and SwiftUI's copy of the
    /// provider); ⌘V copies it once, not a second time that asks "already exists" (run 48497137390 f04).
    @Test func aFileOnTheClipboardTwiceIsPastedOnce() async {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        fixture.pasteboard.files = [readme, readme, URL(filePath: "/project/./README.md")]
        await workspace.select(src).value
        await workspace.actions.paste()?.value
        #expect(await fixture.importer.calls == [
            FakeFileImporter.Call(name: "README.md", folder: src, policy: .refuse),
        ])
    }

    /// The same file under two spellings of its path (`/var/…` and `/private/var/…`, run 48504565731 f04) is pasted
    /// once.
    @Test func aFileOnTheClipboardUnderTwoPathsIsPastedOnce() async throws {
        let folder = FileManager.default.temporaryDirectory
            .appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) } // Cleanup only; a leftover temp folder is harmless.
        let file = folder.appending(path: "two.txt", directoryHint: .notDirectory)
        try Data().write(to: file)
        let canonical = try #require(realpath(file.path(percentEncoded: false), nil))
        defer { free(canonical) }
        let resolved = URL(filePath: String(cString: canonical), directoryHint: .notDirectory)
        try #require(resolved.path(percentEncoded: false) != file.path(percentEncoded: false), "two spellings")
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        fixture.pasteboard.files = [file, resolved]
        await workspace.select(src).value
        await workspace.actions.paste()?.value
        #expect(await fixture.importer.calls == [
            FakeFileImporter.Call(name: "two.txt", folder: src, policy: .refuse),
        ])
    }

    @Test func undoRenamesBackAndRedoRenamesAgain() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        let actions = workspace.actions
        let undoManager = UndoManager()
        undoManager.groupsByEvent = false
        actions.undoManager = undoManager
        let guide = root.appending(path: "GUIDE.md", directoryHint: .notDirectory)
        try actions.perform(.rename, from: actions.menu(for: .treeItem(
            #require(workspace.tree.rows.first { $0.node.name == "README.md" }).node
        )))
        actions.updatePromptText("GUIDE.md")
        undoManager.beginUndoGrouping()
        await actions.confirmPrompt()
        undoManager.endUndoGrouping()
        #expect(undoManager.undoActionName == String(localized: "tree.undo.rename", table: "Workspace"))
        undoManager.undo()
        #expect(await Poll.until { await fixture.fileOperator.calls.count == 2 })
        #expect(await fixture.fileOperator.calls.last == .rename(item: guide, newName: "README.md", root: root))
        #expect(undoManager.canRedo)
        undoManager.redo()
        #expect(await Poll.until { await fixture.fileOperator.calls.count == 3 })
        #expect(await fixture.fileOperator.calls.last == .rename(item: readme, newName: "GUIDE.md", root: root))
    }
}
