import CoreKit
import Foundation
@testable import Kite
import Testing

/// Several tree rows selected (TREEMULTI-A) over fakes: the list's selection, Copy and Copy Path of all, ONE Move to
/// Trash confirmation and ONE Undo that puts all back, and Undo refusing an occupied old place. Tree: `/project`
/// holds `a.txt`, `b.txt`, `c.txt` and `d.txt`.
@MainActor
struct FileTreeMultiSelectionTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private let names = ["a.txt", "b.txt", "c.txt", "d.txt"]

    private func url(_ name: String) -> URL {
        root.appending(path: name, directoryHint: .notDirectory)
    }

    private func start(_ fixture: WorkspaceFixture) async -> (WorkspaceViewModel, Task<Void, Never>) {
        await fixture.lister.setChildren(names.map { FileNodeFactory.file($0, in: root) }, of: root)
        let workspace = fixture.makeWorkspace(project: root)
        let task = Task { await workspace.start() }
        #expect(await Poll.until { workspace.tree.rows.count == names.count })
        return (workspace, task)
    }

    /// A plain click on a.txt, then ⌘-clicks on c.txt and b.txt (as the list reports them).
    private func selectThree(in workspace: WorkspaceViewModel) async {
        let selection = workspace.actions.selection
        selection.listChanged([url("a.txt")])
        #expect(await Poll.until { workspace.selection == url("a.txt") })
        selection.listChanged([url("a.txt"), url("c.txt")])
        selection.listChanged([url("a.txt"), url("b.txt"), url("c.txt")])
    }

    @Test func severalRowsKeepThePrimaryOpenAndCollapseWhenSelectedElsewhere() async {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        await selectThree(in: workspace)
        let selection = workspace.actions.selection
        #expect(selection.listSelection == [url("a.txt"), url("b.txt"), url("c.txt")])
        #expect(selection.selectedURLs == [url("a.txt"), url("b.txt"), url("c.txt")], "tree order")
        #expect(workspace.selection == url("a.txt"), "the primary row stays the workspace's selection")
        selection.selectAll()
        #expect(selection.selectedURLs == names.map(url))
        await workspace.select(url("d.txt")).value
        selection.workspaceSelectionChanged(to: url("d.txt"))
        #expect(selection.listSelection == [url("d.txt")])
    }

    @Test func copyAndCopyPathActOnEverySelectedRow() async {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        await selectThree(in: workspace)
        let actions = workspace.actions
        actions.copySelection()
        #expect(fixture.pasteboard.fileURLs() == [url("a.txt"), url("b.txt"), url("c.txt")])
        let menu = actions.menu(for: actions.treeTarget(for: actions.selection.listSelection))
        actions.perform(.copyPath, from: menu)
        actions.perform(.copyRelativePath, from: menu)
        #expect(fixture.pasteboard.written.suffix(2) == [
            "/project/a.txt\n/project/b.txt\n/project/c.txt", "a.txt\nb.txt\nc.txt",
        ])
        #expect(actions.duplicateSelection() == nil, "Duplicate is for one row")
    }

    @Test func oneConfirmationTrashesAllAndOneUndoPutsAllBack() async throws {
        // The files have readable details, as on disk: the editor may show a.txt's Get Info, which the empty fake
        // reports as unreadable on the banner (gate 50469904688), and the banner must stay empty here.
        let infos = Dictionary(uniqueKeysWithValues: ["a.txt", "b.txt", "c.txt"].map {
            (url($0), FileInfo(url: url($0), isDirectory: false, size: 1, modificationDate: nil))
        })
        let fixture = WorkspaceFixture(fileInfo: FakeFileInfoProvider(infos: infos))
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        let undoManager = UndoManager()
        undoManager.groupsByEvent = false
        workspace.actions.undoManager = undoManager
        await selectThree(in: workspace)
        workspace.actions.trashSelection()
        let request = try #require(workspace.actions.pendingTrash)
        #expect(request.items == [url("a.txt"), url("b.txt"), url("c.txt")])
        undoManager.beginUndoGrouping()
        await workspace.actions.confirmTrash(request)
        undoManager.endUndoGrouping()
        let three = ["a.txt", "b.txt", "c.txt"]
        #expect(await fixture.fileOperator.calls == three.map { .moveToTrash(item: url($0), root: root) })
        #expect(undoManager.undoActionName == String(localized: "tree.undo.trash", table: "Workspace"))
        undoManager.undo()
        #expect(!undoManager.canUndo, "one step")
        #expect(await Poll.until { await fixture.fileOperator.calls.count == 6 })
        #expect(await Array(fixture.fileOperator.calls.suffix(3)) == three.map {
            .moveItem(item: FakeFileOperator.trashFolder.appending(path: $0), destination: url($0), root: root)
        })
        #expect(workspace.errorMessage == nil)
    }

    @Test func undoRefusesAnOccupiedOldPlaceAndPutsBackTheRest() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        let undoManager = UndoManager()
        undoManager.groupsByEvent = false
        workspace.actions.undoManager = undoManager
        await selectThree(in: workspace)
        workspace.actions.trashSelection()
        undoManager.beginUndoGrouping()
        try await workspace.actions.confirmTrash(#require(workspace.actions.pendingTrash))
        undoManager.endUndoGrouping()
        await fixture.fileOperator.setTaken([url("b.txt")]) // A new b.txt was made since.
        undoManager.undo()
        #expect(await Poll.until { await fixture.fileOperator.calls.count == 6 })
        let expected = FileActionError.putBackRefused(name: "b.txt").errorDescription
        #expect(await Poll.until { workspace.errorMessage == expected })
    }

    @Test func aRequestDropsItemsInsideAnotherItem() {
        let src = root.appending(path: "src", directoryHint: .isDirectory)
        let inner = src.appending(path: "main.swift", directoryHint: .notDirectory)
        #expect(TrashRequest(items: [src, inner, url("a.txt")]).items == [src, url("a.txt")])
        #expect(TrashRequest(items: [src, inner]).item == src)
        #expect(TrashRequest(items: [src, url("a.txt")]).item == nil, "several")
    }
}
