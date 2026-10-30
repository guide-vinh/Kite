import CoreKit
import Foundation
@testable import Kite
import Testing

/// Renaming or trashing a file open in an editor tab with unsaved changes (or a folder containing it), over fakes.
/// Tree: `/project` holds folder `src` (with `main.swift`) and `README.md`. With tabs, a rename never asks (every tab
/// at or under the item follows); a trash asks Save / Don't Save / Cancel first, and afterwards the tab stays open
/// with its text and the "deleted on disk" notice instead of closing.
@MainActor
struct FileTreeActionsOpenDocumentTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private var src: URL {
        root.appending(path: "src", directoryHint: .isDirectory)
    }

    private var readme: URL {
        root.appending(path: "README.md", directoryHint: .notDirectory)
    }

    private var mainSwift: URL {
        src.appending(path: "main.swift", directoryHint: .notDirectory)
    }

    /// A started workspace with `file` open in a tab and typed into (dirty). Close the editor and cancel the task at
    /// the end.
    private func startDirty(
        _ fixture: WorkspaceFixture,
        file: URL
    ) async throws -> (WorkspaceViewModel, EditorTab, HostedEditor, Task<Void, Never>) {
        await fixture.lister.setChildren([
            FileNodeFactory.folder("src", in: root),
            FileNodeFactory.file("README.md", in: root),
        ], of: root)
        await fixture.lister.setChildren([FileNodeFactory.file("main.swift", in: src)], of: src)
        fixture.textFiles.setText("one\n", at: file, fingerprint: FakeTextFileService.fingerprint(1))
        let workspace = fixture.makeWorkspace(project: root)
        let task = Task { await workspace.start() }
        #expect(await Poll.until { workspace.tree.isRootLoaded })
        await workspace.select(file).value
        let tab = try #require(workspace.editorTabs.activeTab)
        let document = try #require(tab.editor.document)
        let hosted = try #require(HostedEditor(document: document, editor: tab.editor))
        hosted.type("x")
        #expect(tab.isDirty)
        return (workspace, tab, hosted, task)
    }

    private func menu(for name: String, in workspace: WorkspaceViewModel) throws -> FileContextMenu {
        let node = try #require(workspace.tree.rows.first { $0.node.name == name }).node
        return workspace.actions.menu(for: .treeItem(node))
    }

    private func rename(_ name: String, to newName: String, in workspace: WorkspaceViewModel) async throws {
        try workspace.actions.perform(.rename, from: menu(for: name, in: workspace))
        workspace.actions.updatePromptText(newName)
        await workspace.actions.confirmPrompt()
    }

    // MARK: Rename

    @Test func renamingTheOpenDirtyFileKeepsTheBufferWithTheNewURL() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, tab, hosted, task) = try await startDirty(fixture, file: readme)
        defer { hosted.close(); task.cancel() }
        let buffer = try #require(tab.editor.document?.buffer)
        let guide = root.appending(path: "GUIDE.md", directoryHint: .notDirectory)

        try await rename("README.md", to: "GUIDE.md", in: workspace)
        try await Task.sleep(for: Poll.interval * 4)

        #expect(workspace.unsavedChanges.prompt == nil, "no unsaved-changes question")
        #expect(workspace.selection == guide)
        #expect(workspace.editorTabs.activeTab === tab, "the renamed file's tab is still the active one")
        #expect(workspace.editorTabs.tabs.count == 1)
        #expect(tab.url == guide)
        #expect(tab.editor.document?.url == guide)
        #expect(tab.editor.document?.buffer === buffer)
        #expect(tab.isDirty)
        #expect(buffer.text == "xone\n")
        #expect(buffer.undoManager.canUndo)
        #expect(tab.editor.fileName == "GUIDE.md")
        #expect(fixture.textFiles.saves.isEmpty)
    }

    @Test func renamingTheParentFolderRebasesTheOpenDocument() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, tab, hosted, task) = try await startDirty(fixture, file: mainSwift)
        defer { hosted.close(); task.cancel() }
        let buffer = try #require(tab.editor.document?.buffer)
        let sources = root.appending(path: "Sources", directoryHint: .isDirectory)
        let movedFile = sources.appending(path: "main.swift", directoryHint: .notDirectory)
        // The fake rename returns the folder without a trailing slash; it loads as a folder (Get Info, no tab).
        let renamedFolder = root.appending(path: "Sources", directoryHint: .notDirectory)
        fixture.textFiles.setLoad(.failure(.isDirectory(path: "/project/Sources")), for: renamedFolder)

        try await rename("src", to: "Sources", in: workspace)
        // Selecting the renamed folder shows its Get Info; the dirty tab simply stays in the strip (no question).
        try await Task.sleep(for: Poll.interval * 4)
        #expect(workspace.unsavedChanges.prompt == nil)

        #expect(DirectoryKey(tab.url) == DirectoryKey(movedFile))
        let documentURL = try #require(tab.editor.document?.url)
        #expect(DirectoryKey(documentURL) == DirectoryKey(movedFile))
        #expect(tab.editor.document?.buffer === buffer)
        #expect(tab.isDirty)
        #expect(buffer.text == "xone\n")
        #expect(workspace.editorTabs.tabs.map(\.id) == [tab.id])
    }

    @Test func savingAfterAFolderRenameWritesTheNewPath() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, tab, hosted, task) = try await startDirty(fixture, file: mainSwift)
        defer { hosted.close(); task.cancel() }
        let movedFile = root.appending(path: "Sources/main.swift", directoryHint: .notDirectory)

        try await rename("src", to: "Sources", in: workspace)
        #expect(await tab.editor.save())

        let saved = try #require(fixture.textFiles.saves.first)
        #expect(DirectoryKey(saved.url) == DirectoryKey(movedFile))
        #expect(saved.text == "xone\n")
    }

    // MARK: Trash

    private func confirmTrash(of name: String, in workspace: WorkspaceViewModel) throws -> Task<Void, Never> {
        try workspace.actions.perform(.moveToTrash, from: menu(for: name, in: workspace))
        let request = try #require(workspace.actions.pendingTrash)
        return Task { await workspace.actions.confirmTrash(request) }
    }

    @Test func trashingTheOpenDirtyFileAsksAndCancelTrashesNothing() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, tab, hosted, task) = try await startDirty(fixture, file: readme)
        defer { hosted.close(); task.cancel() }

        let trash = try confirmTrash(of: "README.md", in: workspace)
        #expect(await Poll.until { workspace.unsavedChanges.prompt?.reason == .moveToTrash })
        workspace.unsavedChanges.answer(.cancel)
        await trash.value

        #expect(await fixture.fileOperator.calls.isEmpty)
        #expect(tab.editor.document?.url == readme)
        #expect(tab.isDirty)
        #expect(tab.editor.document?.isDeletedOnDisk == false)
        #expect(workspace.selection == readme)
    }

    @Test func trashingAFolderContainingTheOpenDirtyFileAsks() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, tab, hosted, task) = try await startDirty(fixture, file: mainSwift)
        defer { hosted.close(); task.cancel() }

        let trash = try confirmTrash(of: "src", in: workspace)
        #expect(await Poll.until { workspace.unsavedChanges.prompt?.reason == .moveToTrash })
        workspace.unsavedChanges.answer(.cancel)
        await trash.value

        #expect(await fixture.fileOperator.calls.isEmpty)
        #expect(tab.isDirty)
    }

    /// Save writes the edits before the file goes to the Trash (so the trashed copy holds them); the tab stays open,
    /// clean, with the saved text (the fake keeps the saved fingerprint, so no "deleted" notice here; see
    /// `dontSaveTrashesWithoutAskingTwice`).
    @Test func saveThenTrashWritesFirstAndKeepsTheTab() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, tab, hosted, task) = try await startDirty(fixture, file: readme)
        defer { hosted.close(); task.cancel() }

        let trash = try confirmTrash(of: "README.md", in: workspace)
        #expect(await Poll.until { workspace.unsavedChanges.prompt != nil })
        workspace.unsavedChanges.answer(.save)
        await trash.value

        #expect(fixture.textFiles.saves.map(\.text) == ["xone\n"])
        #expect(await fixture.fileOperator.calls == [.moveToTrash(item: readme, root: root)])
        #expect(workspace.editorTabs.tabs.map(\.id) == [tab.id])
        #expect(!tab.isDirty)
        #expect(tab.editor.document?.buffer.text == "xone\n")
        #expect(workspace.selection == nil)
    }

    @Test func dontSaveTrashesWithoutAskingTwice() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, tab, hosted, task) = try await startDirty(fixture, file: readme)
        defer { hosted.close(); task.cancel() }

        fixture.textFiles.setFingerprint(.success(nil), for: readme) // Gone from disk once trashed.
        let trash = try confirmTrash(of: "README.md", in: workspace)
        #expect(await Poll.until { workspace.unsavedChanges.prompt != nil })
        workspace.unsavedChanges.answer(.dontSave)
        await trash.value
        try await Task.sleep(for: Poll.interval * 4)

        #expect(workspace.unsavedChanges.prompt == nil, "asked once")
        #expect(fixture.textFiles.saves.isEmpty)
        #expect(await fixture.fileOperator.calls == [.moveToTrash(item: readme, root: root)])
        #expect(workspace.editorTabs.tabs.map(\.id) == [tab.id], "the tab stays open")
        #expect(tab.editor.document?.isDeletedOnDisk == true)
        #expect(tab.editor.document?.buffer.text == "xone\n", "the edits are not dropped")
        #expect(workspace.selection == nil)
    }

    @Test func failedSaveAbortsTheTrash() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, tab, hosted, task) = try await startDirty(fixture, file: readme)
        defer { hosted.close(); task.cancel() }
        fixture.textFiles.setSaveResult(.failure(.permissionDenied(path: readme.path(percentEncoded: false))))

        let trash = try confirmTrash(of: "README.md", in: workspace)
        #expect(await Poll.until { workspace.unsavedChanges.prompt != nil })
        workspace.unsavedChanges.answer(.save)
        await trash.value

        #expect(await fixture.fileOperator.calls.isEmpty)
        #expect(tab.isDirty)
        #expect(workspace.errorMessage != nil)
    }
}
