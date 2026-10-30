import CoreKit
import Foundation
@testable import Kite
import Testing

/// The file actions over fakes. Tree: `/project` holds folder `src` (with `main.swift`) and `README.md`.
@MainActor
struct FileTreeActionsViewModelTests {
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

    /// A started workspace whose root is listed. Cancel the returned task at the end of the test.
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

    private func menu(for name: String, in workspace: WorkspaceViewModel) throws -> FileContextMenu {
        try workspace.actions.menu(for: .treeItem(node(name, in: workspace)))
    }

    // MARK: Trash

    @Test func trashNeedsConfirmationAndCancelTrashesNothing() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        let actions = workspace.actions
        try actions.perform(.moveToTrash, from: menu(for: "README.md", in: workspace))
        #expect(actions.pendingTrash?.item == readme)
        #expect(await fixture.fileOperator.calls.isEmpty)
        actions.cancelTrash()
        #expect(actions.pendingTrash == nil)
        #expect(await fixture.fileOperator.calls.isEmpty)
    }

    @Test func confirmingTrashesOnceAndClearsTheTrashedSelection() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        await workspace.select(readme).value
        let actions = workspace.actions
        try actions.perform(.moveToTrash, from: menu(for: "README.md", in: workspace))
        let request = try #require(actions.pendingTrash)
        await actions.confirmTrash(request)
        #expect(await fixture.fileOperator.calls == [.moveToTrash(item: readme, root: root)])
        #expect(actions.pendingTrash == nil)
        #expect(workspace.selection == nil)
    }

    @Test func trashingAFolderClearsASelectionInsideIt() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        await workspace.select(mainSwift).value
        workspace.actions.requestTrash(src)
        try await workspace.actions.confirmTrash(#require(workspace.actions.pendingTrash))
        #expect(workspace.selection == nil)
    }

    @Test func trashingAnotherItemKeepsTheSelection() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        await workspace.select(readme).value
        workspace.actions.requestTrash(src)
        try await workspace.actions.confirmTrash(#require(workspace.actions.pendingTrash))
        #expect(workspace.selection == readme)
    }

    @Test func commandDeleteOnlyAsksForTheSelectedRow() async {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        workspace.actions.trashSelection()
        #expect(workspace.actions.pendingTrash == nil) // No selection: nothing to ask.
        await workspace.select(readme).value
        #expect(workspace.actions.hasSelection)
        workspace.actions.trashSelection()
        #expect(workspace.actions.pendingTrash?.item == readme)
        #expect(await fixture.fileOperator.calls.isEmpty)
    }

    @Test func trashFailureShowsTheBannerAndKeepsTheSelection() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        let error = FileSystemError.trashFailed(readme, code: 7)
        await fixture.fileOperator.setFailure(error)
        await workspace.select(readme).value
        workspace.actions.requestTrash(readme)
        try await workspace.actions.confirmTrash(#require(workspace.actions.pendingTrash))
        #expect(workspace.errorMessage == error.errorDescription)
        #expect(workspace.selection == readme)
    }

    @Test func theProjectRootIsNeverAskedToBeTrashed() async {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        workspace.actions.perform(.moveToTrash, from: workspace.actions.menu(for: .treeBackground))
        workspace.actions.requestTrash(root)
        #expect(workspace.actions.pendingTrash == nil)
    }
}
