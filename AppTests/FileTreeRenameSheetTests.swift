import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// K01 (TREEKEYS, an old defect; TREEQL Q00): Return on a selected tree row set the name prompt but no rename sheet
/// stayed up, while the row menu's Rename (tree unfocused) showed it. The real project window, fakes only
/// (`RealKeyEvent` never posts anything). Each case records the prompt, the sheet and the first responder over two
/// seconds (`SheetTimeline`) and must end with the sheet up and the prompt set.
@MainActor
struct FileTreeRenameSheetTests {
    private static let readme = SnapshotProject.root.appending(path: "README.md", directoryHint: .notDirectory)
    private static let returnKey = Shortcut(key: KeyEquivalent.return.character, modifiers: [])

    /// The real window, Kite classic, README.md selected; the tree list focused when `focused`.
    private func openWindow(focused: Bool) async throws -> (SnapshotProject, WorkspaceViewModel, NSWindow) {
        let project = SnapshotProject(gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)))
        project.fixture.store.set(true, for: AppSettings.sidebarVisible)
        project.fixture.store.set(false, for: AppSettings.terminalVisible)
        let workspace = try #require(await project.open())
        let content = ProjectWindowContent(viewModel: workspace)
            .environment(\.keymap, ShortcutRegistry.keymap(for: .kiteClassic))
        let window = SnapshotRenderer.window(with: content, appearance: .aqua)
        #expect(await Poll.until { workspace.tree.rows.contains { $0.node.url == Self.readme } })
        await workspace.select(Self.readme).value
        if focused {
            workspace.toggleToolWindow(.files)
            #expect(await Poll.until { workspace.toolWindows.focusedToolWindow == .files }, "tree focused")
            #expect(window.firstResponder is NSTableView)
        }
        return (project, workspace, window)
    }

    /// After `start`, the sheet comes up and is still up, with the prompt, at the end of the timeline.
    private func expectSheetStays(
        _ name: String, focused: Bool, start: (WorkspaceViewModel, NSWindow) throws -> Void
    ) async throws {
        let (project, workspace, window) = try await openWindow(focused: focused)
        try start(workspace, window)
        let lines = await SheetTimeline.record(window, actions: workspace.actions)
        let end = SheetTimeline.describe(window, actions: workspace.actions)
        #expect(
            end.hasPrefix("prompt sheet"),
            "\(name): the rename sheet stays up; timeline: \(lines.joined(separator: " | "))"
        )
        workspace.actions.cancelPrompt()
        #expect(await Poll.until { window.attachedSheet == nil })
        await project.close()
        window.close()
    }

    @Test func renameWithTheTreeUnfocusedShowsTheSheet() async throws {
        try await expectSheetStays("unfocused renameSelection", focused: false) { workspace, _ in
            workspace.actions.renameSelection()
        }
    }

    @Test func renameWithTheTreeFocusedShowsTheSheet() async throws {
        try await expectSheetStays("focused renameSelection", focused: true) { workspace, _ in
            workspace.actions.renameSelection()
        }
    }

    @Test func returnInTheFocusedTreeShowsTheSheet() async throws {
        try await expectSheetStays("focused Return", focused: true) { _, window in
            try window.sendEvent(RealKeyEvent.keyDown(for: Self.returnKey))
        }
    }

    /// Diagnostic (K01 root cause): the tree's list gives up the first responder before the prompt is set.
    @Test func renameAfterTheTreeResignsShowsTheSheet() async throws {
        try await expectSheetStays("focused, resigned first", focused: true) { workspace, window in
            window.makeFirstResponder(nil)
            workspace.actions.renameSelection()
        }
    }
}
