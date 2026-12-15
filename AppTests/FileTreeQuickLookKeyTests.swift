import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// TREEQL: Space in the file tree as a real key event in the real project window (fakes only; `RealKeyEvent` never
/// posts anything, the presenter is `FakeQuickLookPresenter`): it reaches the tree, opens Quick Look on the selected
/// row and closes it again, and the tree keeps the keyboard.
@MainActor
struct FileTreeQuickLookKeyTests {
    private static let readme = SnapshotProject.root.appending(path: "README.md", directoryHint: .notDirectory)

    @Test func spaceOnTheSelectedRowOpensQuickLookAndSpaceAgainClosesIt() async throws {
        let project = SnapshotProject(gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)))
        project.fixture.store.set(true, for: AppSettings.sidebarVisible)
        project.fixture.store.set(false, for: AppSettings.terminalVisible)
        let workspace = try #require(await project.open())
        let window = SnapshotRenderer.window(with: ProjectWindowContent(viewModel: workspace), appearance: .aqua)
        #expect(await Poll.until { workspace.tree.rows.contains { $0.node.url == Self.readme } })
        await workspace.select(Self.readme).value
        workspace.toggleToolWindow(.files)
        #expect(await Poll.until { workspace.toolWindows.focusedToolWindow == .files }, "tree focused")
        let quickLook = project.fixture.quickLook
        let space = ShortcutRegistry.quickLookTreeItem

        try window.sendEvent(RealKeyEvent.keyDown(for: space))
        #expect(await Poll.until { !quickLook.calls.isEmpty }, "the key reaches the tree")
        #expect(quickLook.calls.map(\.files) == [[Self.readme]])
        #expect(quickLook.calls.first?.index == 0)
        try window.sendEvent(RealKeyEvent.keyDown(for: space))
        #expect(await Poll.until { quickLook.closeCalls == 1 }, "Space again closes the panel")
        #expect(quickLook.calls.count == 1)
        #expect(window.firstResponder is NSTableView, "the tree keeps the keyboard")
        await project.close()
        window.close()
    }
}
