import CoreKit
import Foundation
@testable import Kite
import Testing

/// TREEQL: Quick Look from the Files tree over a fake presenter. Tree: `/project` holds folder `src` and `README.md`.
@MainActor
struct FileTreeQuickLookViewModelTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private var src: URL {
        root.appending(path: "src", directoryHint: .isDirectory)
    }

    private var readme: URL {
        root.appending(path: "README.md", directoryHint: .notDirectory)
    }

    /// A clock the test moves by hand (the type-select window).
    private final class ManualClock {
        var now = ContinuousClock.now
    }

    private func start(_ fixture: WorkspaceFixture) async -> (WorkspaceViewModel, Task<Void, Never>) {
        await fixture.lister.setChildren([
            FileNodeFactory.folder("src", in: root),
            FileNodeFactory.file("README.md", in: root),
        ], of: root)
        let workspace = fixture.makeWorkspace(project: root)
        let task = Task { await workspace.start() }
        #expect(await Poll.until { workspace.tree.rows.count == 2 })
        return (workspace, task)
    }

    private func node(_ name: String, in workspace: WorkspaceViewModel) throws -> FileNode {
        try #require(workspace.tree.rows.first { $0.node.name == name }).node
    }

    @Test func theRowMenuHandsTheClickedRowToThePresenterFolderToo() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        let actions = workspace.actions
        let id = actions.quickLook.followerID
        try actions.perform(.quickLook, from: actions.menu(for: .treeItem(node("README.md", in: workspace))))
        try actions.perform(.quickLook, from: actions.menu(for: .treeItem(node("src", in: workspace))))
        #expect(fixture.quickLook.calls == [
            .init(files: [readme], index: 0, followerID: id),
            .init(files: [src], index: 0, followerID: id),
        ])
        actions.perform(.quickLook, from: actions.menu(for: .treeBackground))
        #expect(fixture.quickLook.calls.count == 2, "the project root's item is disabled")
    }

    @Test func spaceOpensTheSelectedRowAndSpaceAgainCloses() async {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        let quickLook = workspace.actions.quickLook
        #expect(!quickLook.space(), "nothing selected: the key goes on")
        await workspace.select(readme).value
        #expect(quickLook.space())
        #expect(fixture.quickLook.calls == [.init(files: [readme], index: 0, followerID: quickLook.followerID)])
        #expect(quickLook.isShowing)
        #expect(quickLook.space())
        #expect(fixture.quickLook.closeCalls == 1)
        #expect(!quickLook.isShowing)
        #expect(fixture.quickLook.calls.count == 1, "the second Space only closes")
    }

    @Test func spaceIsTheNameSheetsWhileItIsOpen() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        await workspace.select(readme).value
        let actions = workspace.actions
        try actions.perform(.rename, from: actions.menu(for: .treeItem(node("README.md", in: workspace))))
        #expect(actions.namePrompt != nil)
        #expect(!actions.quickLook.space())
        #expect(fixture.quickLook.calls.isEmpty)
    }

    @Test func spaceDuringATypeSelectIsPartOfTheTypedName() async {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        await workspace.select(readme).value
        let clock = ManualClock()
        let quickLook = FileTreeQuickLookViewModel(presenter: fixture.quickLook, tree: workspace.tree) { clock.now }
        quickLook.currentSelection = { workspace.selection }
        quickLook.typeSelectKeyTyped()
        clock.now += .milliseconds(900)
        #expect(!quickLook.space(), "a letter typed 0.9 s ago: the space belongs to the type-select")
        clock.now += .milliseconds(900)
        #expect(!quickLook.space(), "the space itself kept the type-select going")
        clock.now += Timing.treeTypeSelectWindow
        #expect(quickLook.space())
        #expect(fixture.quickLook.calls.map(\.files) == [[readme]])
    }

    @Test func arrowsTypedIntoThePanelMoveTheSelectionAndThePanelFollows() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        let rows = workspace.tree.rows.map(\.node.url)
        let first = try #require(rows.first)
        let second = try #require(rows.last)
        await workspace.select(first).value
        #expect(workspace.actions.quickLook.space())
        fixture.quickLook.type(.next)
        #expect(workspace.selection == second)
        #expect(fixture.quickLook.calls.last?.files == [second])
        fixture.quickLook.type(.next)
        #expect(workspace.selection == second, "no wrap past the last row")
        #expect(fixture.quickLook.calls.count == 2)
        fixture.quickLook.type(.previous)
        #expect(workspace.selection == first)
        #expect(fixture.quickLook.calls.last?.files == [first])
        fixture.quickLook.type(.toggle)
        #expect(!workspace.actions.quickLook.isShowing)
    }

    @Test func theOpenPanelFollowsTheSelectionAndAClosedOneStaysClosed() async {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        let quickLook = workspace.actions.quickLook
        quickLook.selectionChanged(to: readme)
        #expect(fixture.quickLook.calls.isEmpty, "no panel open: a selection change shows nothing")
        await workspace.select(readme).value
        #expect(quickLook.space())
        quickLook.selectionChanged(to: src)
        #expect(fixture.quickLook.calls.last?.files == [src])
        quickLook.selectionChanged(to: src)
        #expect(fixture.quickLook.calls.count == 2, "the same row is not reloaded")
        fixture.quickLook.closeByUser()
        quickLook.selectionChanged(to: readme)
        #expect(fixture.quickLook.calls.count == 2, "closed with Esc: it stays closed")
    }

    @Test func noSelectionAndTheTreeGoingAwayCloseThePanel() async {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        let quickLook = workspace.actions.quickLook
        await workspace.select(readme).value
        #expect(quickLook.space())
        quickLook.selectionChanged(to: nil)
        #expect(fixture.quickLook.closeCalls == 1)
        #expect(quickLook.space())
        quickLook.close()
        #expect(fixture.quickLook.closeCalls == 2)
        fixture.quickLook.preview([readme], at: 0) // The terminal's image viewer takes the panel over.
        quickLook.close()
        #expect(fixture.quickLook.closeCalls == 2, "another source's panel stays")
    }
}
