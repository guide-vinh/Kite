import CoreKit
import Foundation
@testable import Kite
import Testing

/// Renaming or trashing the file open with unsaved changes (or a folder containing it), over fakes. Tree: `/project`
/// holds folder `src` (with `main.swift`) and `README.md`.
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

    /// A started workspace with `file` open and typed into (dirty). Close the editor and cancel the task at the end.
    private func startDirty(
        _ fixture: WorkspaceFixture,
        file: URL
    ) async throws -> (WorkspaceViewModel, HostedEditor, Task<Void, Never>) {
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
        let document = try #require(workspace.editor.document)
        let hosted = try #require(HostedEditor(document: document, editor: workspace.editor))
        hosted.type("x")
        #expect(workspace.editor.isDirty)
        return (workspace, hosted, task)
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
        let (workspace, hosted, task) = try await startDirty(fixture, file: readme)
        defer { hosted.close(); task.cancel() }
        let buffer = try #require(workspace.editor.document?.buffer)
        let guide = root.appending(path: "GUIDE.md", directoryHint: .notDirectory)

        try await rename("README.md", to: "GUIDE.md", in: workspace)
        try await Task.sleep(for: Poll.interval * 4)

        #expect(workspace.unsavedChanges.prompt == nil, "no unsaved-changes question")
        #expect(workspace.selection == guide)
        #expect(workspace.editor.document?.url == guide)
        #expect(workspace.editor.document?.buffer === buffer)
        #expect(workspace.editor.isDirty)
        #expect(buffer.text == "xone\n")
        #expect(buffer.undoManager.canUndo)
        #expect(workspace.editor.fileName == "GUIDE.md")
        #expect(fixture.textFiles.saves.isEmpty)
    }

    @Test func renamingTheParentFolderRebasesTheOpenDocument() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, hosted, task) = try await startDirty(fixture, file: mainSwift)
        defer { hosted.close(); task.cancel() }
        let buffer = try #require(workspace.editor.document?.buffer)
        let sources = root.appending(path: "Sources", directoryHint: .isDirectory)
        let movedFile = sources.appending(path: "main.swift", directoryHint: .notDirectory)

        try await rename("src", to: "Sources", in: workspace)
        // Selecting the renamed folder leaves the document, which asks as usual; Cancel keeps it open.
        #expect(await Poll.until { workspace.unsavedChanges.prompt != nil })
        workspace.unsavedChanges.answer(.cancel)
        #expect(await Poll.until { workspace.selection.map(DirectoryKey.init) == DirectoryKey(movedFile) })

        let documentURL = try #require(workspace.editor.document?.url)
        #expect(DirectoryKey(documentURL) == DirectoryKey(movedFile))
        #expect(workspace.editor.document?.buffer === buffer)
        #expect(workspace.editor.isDirty)
        #expect(buffer.text == "xone\n")
    }

    @Test func savingAfterAFolderRenameWritesTheNewPath() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, hosted, task) = try await startDirty(fixture, file: mainSwift)
        defer { hosted.close(); task.cancel() }
        let movedFile = root.appending(path: "Sources/main.swift", directoryHint: .notDirectory)

        try await rename("src", to: "Sources", in: workspace)
        #expect(await Poll.until { workspace.unsavedChanges.prompt != nil })
        workspace.unsavedChanges.answer(.save)
        #expect(await Poll.until { !fixture.textFiles.saves.isEmpty })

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
        let (workspace, hosted, task) = try await startDirty(fixture, file: readme)
        defer { hosted.close(); task.cancel() }

        let trash = try confirmTrash(of: "README.md", in: workspace)
        #expect(await Poll.until { workspace.unsavedChanges.prompt?.reason == .moveToTrash })
        workspace.unsavedChanges.answer(.cancel)
        await trash.value

        #expect(await fixture.fileOperator.calls.isEmpty)
        #expect(workspace.editor.document?.url == readme)
        #expect(workspace.editor.isDirty)
        #expect(workspace.selection == readme)
    }

    @Test func trashingAFolderContainingTheOpenDirtyFileAsks() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, hosted, task) = try await startDirty(fixture, file: mainSwift)
        defer { hosted.close(); task.cancel() }

        let trash = try confirmTrash(of: "src", in: workspace)
        #expect(await Poll.until { workspace.unsavedChanges.prompt?.reason == .moveToTrash })
        workspace.unsavedChanges.answer(.cancel)
        await trash.value

        #expect(await fixture.fileOperator.calls.isEmpty)
        #expect(workspace.editor.isDirty)
    }

    @Test func saveThenTrashWritesFirstAndClosesTheDocument() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, hosted, task) = try await startDirty(fixture, file: readme)
        defer { hosted.close(); task.cancel() }

        let trash = try confirmTrash(of: "README.md", in: workspace)
        #expect(await Poll.until { workspace.unsavedChanges.prompt != nil })
        workspace.unsavedChanges.answer(.save)
        await trash.value

        #expect(fixture.textFiles.saves.map(\.text) == ["xone\n"])
        #expect(await fixture.fileOperator.calls == [.moveToTrash(item: readme, root: root)])
        #expect(await Poll.until { workspace.editor.document == nil })
        #expect(workspace.selection == nil)
    }

    @Test func dontSaveTrashesWithoutAskingTwice() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, hosted, task) = try await startDirty(fixture, file: readme)
        defer { hosted.close(); task.cancel() }

        let trash = try confirmTrash(of: "README.md", in: workspace)
        #expect(await Poll.until { workspace.unsavedChanges.prompt != nil })
        workspace.unsavedChanges.answer(.dontSave)
        await trash.value
        try await Task.sleep(for: Poll.interval * 4)

        #expect(workspace.unsavedChanges.prompt == nil, "asked once")
        #expect(fixture.textFiles.saves.isEmpty)
        #expect(await fixture.fileOperator.calls == [.moveToTrash(item: readme, root: root)])
        #expect(workspace.editor.document == nil)
        #expect(workspace.selection == nil)
    }

    @Test func failedSaveAbortsTheTrash() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, hosted, task) = try await startDirty(fixture, file: readme)
        defer { hosted.close(); task.cancel() }
        fixture.textFiles.setSaveResult(.failure(.permissionDenied(path: readme.path(percentEncoded: false))))

        let trash = try confirmTrash(of: "README.md", in: workspace)
        #expect(await Poll.until { workspace.unsavedChanges.prompt != nil })
        workspace.unsavedChanges.answer(.save)
        await trash.value

        #expect(await fixture.fileOperator.calls.isEmpty)
        #expect(workspace.editor.isDirty)
        #expect(workspace.errorMessage != nil)
    }
}
