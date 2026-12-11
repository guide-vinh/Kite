import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// EDSTRIP (crossmode b6, run 48622643347): the pill's accessibility action "Rename Tab…" (VoiceOver's Actions rotor,
/// an `AXPerformAction`) opened the rename field without the keyboard, so the typed name went elsewhere and the tab
/// kept "zsh". The context menu's Rename Tab… gives the field the keyboard (ADR 2026-12-10
/// tab-rename-field-keeps-the-keyboard); the accessibility action must do the same. In the panel alone, and in the
/// project window with an editor split whose left pane has the keyboard (as in b6).
@MainActor
@Suite(.serialized)
struct TerminalTabRenameAccessibilityHostedTests {
    private static let project = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)
    private static let size = NSSize(width: 800, height: 400)
    private static let newName = "renamed-term"
    private static let locale = Locale(identifier: "en")

    private static var renameAction: String {
        String(
            localized: "terminal.tab.rename", table: "Terminal", bundle: LocalizedBundle.bundle(for: locale),
            locale: locale
        )
    }

    /// The rename field that has the keyboard (its field editor is the first responder), if any.
    private func editingField(in window: NSWindow) -> FocusOnAppearTextField? {
        guard let editor = window.firstResponder as? NSTextView, editor.isFieldEditor else {
            return nil
        }
        return (editor.delegate as AnyObject?) as? FocusOnAppearTextField
    }

    /// Performs Rename Tab… on the first pill that offers it, then types the new name and Return into whatever has
    /// the keyboard, as the live check's hook does (`window.sendEvent`).
    private func renameByAccessibility(in window: NSWindow) async throws {
        let pill = try #require(await AccessibilityElementFinder.element(withAction: Self.renameAction, in: window))
        #expect(AccessibilityElementFinder.perform(action: Self.renameAction, on: pill))
        #expect(await Poll.until { editingField(in: window) != nil }, "the rename field has the keyboard")
        try await Task.sleep(for: SnapshotRenderer.settleTime) // What comes after the field appeared, too.
        #expect(editingField(in: window) != nil, "and keeps it")
        if let editor = editingField(in: window)?.currentEditor() as? NSTextView {
            editor.insertText(Self.newName, replacementRange: editor.selectedRange())
            editor.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        }
    }

    @Test(arguments: [false, true])
    func theActionGivesTheFieldTheKeyboardInThePanel(onOtherPill: Bool) async throws {
        let fixture = WorkspaceFixture()
        let workspace = fixture.makeWorkspace(project: Self.project)
        await workspace.environmentLoader.load()
        let terminal = workspace.terminal
        await terminal.activate()
        if onOtherPill {
            terminal.newTab()
            #expect(await Poll.until { terminal.panelTabs.count == 2 }, "two tabs")
        }
        let renamed = try #require(terminal.panelTabs.first)
        let panel = TerminalPanelView(viewModel: terminal, drag: TabStripDragHandler(workspace: workspace))
            .environment(\.locale, Self.locale)
        let window = HostingWindowFactory.makeWindow(with: panel, size: Self.size, appearsKey: true)
        window.orderFront(nil)
        defer {
            window.close()
            workspace.close()
        }
        try await Task.sleep(for: SnapshotRenderer.settleTime)

        try await renameByAccessibility(in: window)
        #expect(renamed.customName == Self.newName)
    }

    @Test func theActionGivesTheFieldTheKeyboardOverAFocusedEditorSplit() async throws {
        let shot = try #require(await BranchSnapshotWindow(BranchSnapshotWindow.Options()))
        shot.window.orderFront(nil)
        defer { Task { await shot.close() } }
        let workspace = shot.workspace
        await SnapshotSessions.openTabs(1, in: workspace.terminal)
        shot.project.fixture.textFiles.setText(
            "name: Kite\n", at: SnapshotProject.selectedFile, fingerprint: FakeTextFileService.fingerprint(1)
        )
        await workspace.editorTabs.open(SnapshotProject.selectedFile, mode: .permanent)
        await workspace.splitActiveEditorTab()?.value
        await workspace.focusEditorPane(.primary)?.value
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let renamed = try #require(workspace.terminal.panelTabs.first)

        try await renameByAccessibility(in: shot.window)
        #expect(renamed.customName == Self.newName)
    }
}
