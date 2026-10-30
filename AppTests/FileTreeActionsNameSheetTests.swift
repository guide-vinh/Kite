import CoreKit
import Foundation
@testable import Kite
import Testing

/// New File…, New Folder… and Rename… through the name sheet, over fakes. Tree: `/project` holds folder `src`
/// (with `main.swift`) and `README.md`.
@MainActor
struct FileTreeActionsNameSheetTests {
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

    private func node(_ name: String, in workspace: WorkspaceViewModel) throws -> FileNode {
        try #require(workspace.tree.rows.first { $0.node.name == name }).node
    }

    @Test func newFileInAFolderCreatesListsTheFolderAndSelectsTheFile() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        let actions = workspace.actions
        let menu = try actions.menu(for: .treeItem(node("src", in: workspace)))
        actions.perform(.newFile, from: menu)
        let prompt = try #require(actions.namePrompt)
        #expect(prompt.kind == .newFile)
        #expect(prompt.folder == src)
        // The fake disk now holds the new file; the tree must list `src` without waiting for an FS event.
        await fixture.lister.setChildren([
            FileNodeFactory.file("main.swift", in: src), FileNodeFactory.file("new file.swift", in: src),
        ], of: src)
        actions.updatePromptText("new file.swift")
        await actions.confirmPrompt()
        let created = src.appending(path: "new file.swift", directoryHint: .notDirectory)
        #expect(await fixture.fileOperator.calls == [.createFile(name: "new file.swift", directory: src, root: root)])
        #expect(actions.namePrompt == nil)
        #expect(workspace.selection == created)
        #expect(await fixture.lister.listCount(of: src) == 1)
        #expect(workspace.tree.isExpanded(src))
        #expect(workspace.tree.rows.map(\.node.name) == ["src", "main.swift", "new file.swift", "README.md"])
    }

    @Test func newFolderOnAFileCreatesInItsParent() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        let actions = workspace.actions
        try actions.perform(.newFolder, from: actions.menu(for: .treeItem(node("README.md", in: workspace))))
        #expect(actions.namePrompt?.kind == .newFolder)
        await fixture.lister.clearLog()
        actions.updatePromptText("docs")
        await actions.confirmPrompt()
        let calls = await fixture.fileOperator.calls
        #expect(calls.count == 1)
        let call = try #require(calls.first)
        guard case let .createFolder(name, directory, callRoot) = call else {
            Issue.record("Expected createFolder, got \(call)")
            return
        }
        #expect(name == "docs")
        #expect(directory.standardizedFileURL == root.standardizedFileURL)
        #expect(callRoot == root)
        #expect(workspace.selection?.lastPathComponent == "docs")
        #expect(await fixture.lister.listCount(of: root) == 1) // The parent (root) was listed again at once.
    }

    @Test func renameStartsWithTheCurrentNameAndSelectsTheRenamedItem() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        let actions = workspace.actions
        try actions.perform(.rename, from: actions.menu(for: .treeItem(node("README.md", in: workspace))))
        let prompt = try #require(actions.namePrompt)
        #expect(prompt.text == "README.md")
        #expect(prompt.kind == .rename(item: readme, isFolder: false))
        await fixture.lister.clearLog()
        actions.updatePromptText("GUIDE.md")
        await actions.confirmPrompt()
        #expect(await fixture.fileOperator.calls == [.rename(item: readme, newName: "GUIDE.md", root: root)])
        #expect(workspace.selection == root.appending(path: "GUIDE.md", directoryHint: .notDirectory))
        #expect(await fixture.lister.listCount(of: root) == 1)
    }

    @Test func returnRenamesTheSelectedRow() async {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        workspace.actions.renameSelection()
        #expect(workspace.actions.namePrompt == nil) // Nothing selected.
        await workspace.select(src).value
        workspace.actions.renameSelection()
        #expect(workspace.actions.namePrompt?.kind == .rename(item: src, isFolder: true))
        #expect(workspace.actions.namePrompt?.text == "src")
    }

    @Test(arguments: ["a/b", "..", "x:y", ""])
    func invalidNameKeepsTheSheetOpenWithAMessageAndCallsNothing(name: String) async throws {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        let actions = workspace.actions
        actions.perform(.newFile, from: actions.menu(for: .treeBackground))
        if !name.isEmpty {
            actions.updatePromptText(name)
        }
        await actions.confirmPrompt()
        let prompt = try #require(actions.namePrompt)
        #expect(!prompt.isValid)
        #expect(prompt.validationMessage == FileSystemError.invalidName(name).errorDescription)
        #expect(await fixture.fileOperator.calls.isEmpty)
        #expect(workspace.errorMessage == nil)
    }

    @Test func serviceFailureShowsTheBannerAndClosesTheSheet() async {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        let taken = FileSystemError.nameTaken(readme)
        await fixture.fileOperator.setFailure(taken)
        let actions = workspace.actions
        actions.perform(.newFile, from: actions.menu(for: .treeBackground))
        actions.updatePromptText("README.md")
        await actions.confirmPrompt()
        #expect(workspace.errorMessage == taken.errorDescription)
        #expect(actions.namePrompt == nil)
        #expect(workspace.selection == nil)
    }

    @Test func cancelClosesTheSheetWithoutCalls() async {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        workspace.actions.perform(.newFolder, from: workspace.actions.menu(for: .treeBackground))
        workspace.actions.updatePromptText("docs")
        workspace.actions.cancelPrompt()
        #expect(workspace.actions.namePrompt == nil)
        #expect(await fixture.fileOperator.calls.isEmpty)
    }
}
