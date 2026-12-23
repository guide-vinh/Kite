import CoreKit
import Foundation
@testable import Kite
import Testing

/// Finder's rule in the Files tree (ADR 2026-12-24-a-press-selects-the-row-a-click-opens-it) over fakes: a press
/// selects its row and opens nothing, the click it ends as opens it once, a drag leaves it selected only.
@MainActor
struct FileTreePressSelectionTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private let names = ["a.txt", "b.txt", "c.txt"]
    private let fixture = WorkspaceFixture()

    private func url(_ name: String) -> URL {
        root.appending(path: name, directoryHint: .notDirectory)
    }

    /// A tree with the workspace's selection and the rows it was asked to open.
    private func makeSelection() async -> (selection: FileTreeSelectionViewModel, log: Log, task: Task<Void, Never>) {
        await fixture.lister.setChildren(names.map { FileNodeFactory.file($0, in: root) }, of: root)
        let workspace = fixture.makeWorkspace(project: root)
        let task = Task { await workspace.start() }
        #expect(await Poll.until { workspace.tree.rows.count == names.count })
        let selection = FileTreeSelectionViewModel(tree: workspace.tree)
        let log = Log()
        log.tree = workspace.tree
        selection.currentSelection = { log.selected }
        selection.onFollow = { log.selected = $0 }
        selection.onSelect = {
            log.selected = $0
            log.opened.append($0?.lastPathComponent ?? "none")
        }
        return (selection, log, task)
    }

    private final class Log {
        var selected: URL?
        var opened: [String] = []
        var tree: FileTreeViewModel?
    }

    @Test func aPressSelectsWithoutOpeningAndItsClickOpensOnce() async {
        let (selection, log, task) = await makeSelection()
        defer { task.cancel() }
        selection.rowPressed(url("b.txt"))
        #expect(selection.listSelection == [url("b.txt")])
        #expect(log.opened.isEmpty, "the press may start a drag")
        selection.rowClicked(url("b.txt"))
        #expect(log.opened == ["b.txt"])
        selection.rowClicked(url("b.txt"))
        #expect(log.opened == ["b.txt"], "a second click opens nothing more")
    }

    /// The list may report the click itself before the tree hears of it.
    @Test func theListsOwnChangeAndTheClickOpenOnce() async {
        let (selection, log, task) = await makeSelection()
        defer { task.cancel() }
        selection.rowPressed(url("b.txt"))
        selection.listChanged([url("b.txt")])
        selection.rowClicked(url("b.txt"))
        #expect(log.opened == ["b.txt"])
    }

    @Test func aRowLeftSelectedByADragOpensAtItsNextClick() async {
        let (selection, log, task) = await makeSelection()
        defer { task.cancel() }
        selection.rowPressed(url("b.txt")) // A drag: no click.
        selection.workspaceSelectionChanged(to: url("b.txt")) // The view hears of the new selection.
        selection.rowClicked(url("b.txt"))
        #expect(log.opened == ["b.txt"])
    }

    @Test func aSelectionMadeElsewhereForgetsThePress() async {
        let (selection, log, task) = await makeSelection()
        defer { task.cancel() }
        selection.rowPressed(url("b.txt"))
        log.selected = url("c.txt") // An editor tab was activated.
        selection.workspaceSelectionChanged(to: url("c.txt"))
        log.selected = url("b.txt")
        selection.workspaceSelectionChanged(to: url("b.txt"))
        selection.rowClicked(url("b.txt"))
        #expect(log.opened.isEmpty, "b.txt is shown already")
    }

    @Test func aPressOutsideSeveralSelectedRowsSelectsThatRowAlone() async {
        let (selection, log, task) = await makeSelection()
        defer { task.cancel() }
        selection.listChanged([url("a.txt")])
        selection.listChanged([url("a.txt"), url("b.txt")])
        #expect(selection.isMultiple)
        selection.rowPressed(url("c.txt"))
        #expect(selection.selectedURLs == [url("c.txt")])
        #expect(log.opened == ["a.txt"], "only the first click opened a file")
    }

    /// The menu of a row outside several selected rows selects it without opening it; closed, a click opens the row.
    @Test func aRowSelectedByItsMenuOpensAtItsNextClick() async {
        let (selection, log, task) = await makeSelection()
        defer { task.cancel() }
        selection.listChanged([url("a.txt")])
        selection.listChanged([url("a.txt"), url("b.txt")])
        selection.menuOpened(on: [url("c.txt")])
        selection.workspaceSelectionChanged(to: url("c.txt")) // The view hears of the new selection.
        #expect(selection.selectedURLs == [url("c.txt")])
        #expect(log.opened == ["a.txt"], "the menu opens no file")
        selection.rowClicked(url("c.txt")) // Selected already: the list reports no change.
        #expect(log.opened == ["a.txt", "c.txt"])
        selection.rowClicked(url("c.txt"))
        #expect(log.opened == ["a.txt", "c.txt"], "once")
    }

    /// ⌘-click takes the open row out, then the other row's file is gone: the row left was never opened.
    @Test func theLastOfSeveralRowsOpensAtItsNextClick() async {
        let (selection, log, task) = await makeSelection()
        defer { task.cancel() }
        selection.listChanged([url("a.txt")])
        selection.listChanged([url("a.txt"), url("b.txt")])
        selection.listChanged([url("a.txt"), url("b.txt"), url("c.txt")])
        selection.listChanged([url("b.txt"), url("c.txt")])
        #expect(log.selected == url("b.txt"))
        await fixture.lister.setChildren(["a.txt", "b.txt"].map { FileNodeFactory.file($0, in: root) }, of: root)
        await log.tree?.refresh(root)
        #expect(selection.selectedURLs == [url("b.txt")])
        #expect(log.opened == ["a.txt"])
        selection.rowClicked(url("b.txt"))
        #expect(log.opened == ["a.txt", "b.txt"])
    }
}
