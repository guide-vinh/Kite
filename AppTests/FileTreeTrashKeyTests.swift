import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// ⌫ in the file tree as a real key event in the real project window (fakes only; `RealKeyEvent` never posts anything):
/// the JetBrains preset's second Move to Trash key asks first, and Kite classic has no such key. The dialog is answered
/// with its own buttons, as a user does (`AlertSheetProbe`), and the window closes only after the alert is gone.
@MainActor
struct FileTreeTrashKeyTests {
    private static let readme = SnapshotProject.root.appending(path: "README.md", directoryHint: .notDirectory)
    private static let backspace = Shortcut(key: KeyEquivalent.delete.character, modifiers: [])

    /// The real window under `preset` with the tree focused and README.md selected.
    private func focusedTree(_ preset: KeymapPreset) async throws -> (SnapshotProject, WorkspaceViewModel, NSWindow) {
        let project = SnapshotProject(gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)))
        project.fixture.store.set(true, for: AppSettings.sidebarVisible)
        project.fixture.store.set(false, for: AppSettings.terminalVisible)
        let workspace = try #require(await project.open())
        let content = ProjectWindowContent(viewModel: workspace)
            .environment(\.keymap, ShortcutRegistry.keymap(for: preset))
        let window = SnapshotRenderer.window(with: content, appearance: .aqua)
        #expect(await Poll.until { workspace.tree.rows.contains { $0.node.url == Self.readme } })
        await workspace.select(Self.readme).value
        workspace.toggleToolWindow(.files)
        #expect(await Poll.until { workspace.toolWindows.focusedToolWindow == .files }, "tree focused")
        #expect(window.firstResponder is NSTableView)
        return (project, workspace, window)
    }

    @Test func backspaceUnderJetBrainsAsksAndMovesNothingUntilConfirmed() async throws {
        let (project, workspace, window) = try await focusedTree(.jetBrains)
        let probe = AlertSheetProbe(window: window)
        try window.sendEvent(RealKeyEvent.keyDown(for: Self.backspace))
        #expect(await Poll.until { workspace.actions.pendingTrash != nil }, "the key reaches the tree")
        let request = try #require(workspace.actions.pendingTrash)
        #expect(request.item == Self.readme)
        #expect(await project.fixture.fileOperator.calls.isEmpty, "nothing moves before the answer")

        try await probe.press(String(localized: "trash.confirm.button", table: "Workspace"))
        #expect(await Poll.until { await project.fixture.fileOperator.calls.count == 1 })
        #expect(probe.endsFromRender == 0, "the alert closed from its own button, not from a SwiftUI render pass")
        await project.close()
        window.close()
    }

    /// S19 (ADR 2026-12-11 trash-confirm-default): "Move to Trash" is the alert's default button (Return); Esc
    /// (checked live, smallux step) cancels. The sheet is attached before SwiftUI gives its buttons their key
    /// equivalents, so this waits for them.
    @Test func moveToTrashIsTheDefaultButton() async throws {
        let (project, workspace, window) = try await focusedTree(.jetBrains)
        let probe = AlertSheetProbe(window: window)
        try window.sendEvent(RealKeyEvent.keyDown(for: Self.backspace))
        #expect(await Poll.until { workspace.actions.pendingTrash != nil }, "the key reaches the tree")
        let trash = String(localized: "trash.confirm.button", table: "Workspace")
        let cancel = String(localized: "trash.confirm.cancel", table: "Workspace")
        func button(_ title: String) -> NSButton? {
            FirstClickProbe.views(of: NSButton.self, under: window.attachedSheet?.contentView)
                .first { $0.title == title }
        }
        let settled = await Poll.until { button(trash)?.keyEquivalent == "\r" }
        #expect(settled, "Return presses Move to Trash: \(button(trash)?.keyEquivalent.debugDescription ?? "none")")
        #expect(button(cancel)?.keyEquivalent != "\r", "Cancel is not the default")
        try await probe.press(cancel)
        #expect(await project.fixture.fileOperator.calls.isEmpty)
        await project.close()
        window.close()
    }

    @Test func backspaceUnderJetBrainsThenCancelMovesNothing() async throws {
        let (project, workspace, window) = try await focusedTree(.jetBrains)
        let probe = AlertSheetProbe(window: window)
        try window.sendEvent(RealKeyEvent.keyDown(for: Self.backspace))
        #expect(await Poll.until { workspace.actions.pendingTrash != nil }, "the key reaches the tree")
        try await probe.press(String(localized: "trash.confirm.cancel", table: "Workspace"))
        #expect(await Poll.until { workspace.actions.pendingTrash == nil })
        #expect(probe.endsFromRender == 0, "the alert closed from its own button, not from a SwiftUI render pass")
        #expect(await project.fixture.fileOperator.calls.isEmpty)
        await project.close()
        window.close()
    }

    @Test func backspaceUnderKiteClassicDoesNothing() async throws {
        let (project, workspace, window) = try await focusedTree(.kiteClassic)
        try window.sendEvent(RealKeyEvent.keyDown(for: Self.backspace))
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(workspace.actions.pendingTrash == nil)
        #expect(await project.fixture.fileOperator.calls.isEmpty)
        await project.close()
        window.close()
    }
}
