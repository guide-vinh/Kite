import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Rename Tab… from the context menu of a pill that is not selected, in the panel as the app hosts it (with its pill
/// drags, DRAGTABS): the rename selects the pill, and the selection's animation fades the old pill out. The pill's drag
/// modifier used to branch on "renaming", which gave the pill a new identity: the fading copy and the new one both
/// showed a rename field, the second took the keyboard from the first, and the first committed and closed both
/// (live row t05 T25, runs 48553781410, 48561996668, 48562011524).
@MainActor
@Suite(.serialized)
struct TerminalTabRenameMenuHostedTests {
    private static let project = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)
    private static let size = NSSize(width: 800, height: 400)

    private func renameFields(in view: NSView) -> [FocusOnAppearTextField] {
        let own: [FocusOnAppearTextField] = (view as? FocusOnAppearTextField).map { [$0] } ?? []
        return own + view.subviews.flatMap(renameFields(in:))
    }

    /// The rename field that has the keyboard (its field editor is the first responder), if any.
    private func editingField(in window: NSWindow) -> FocusOnAppearTextField? {
        guard let editor = window.firstResponder as? NSTextView, editor.isFieldEditor else {
            return nil
        }
        // The field being edited is the field editor's delegate (typed only as the delegate protocol).
        let edited = editor.delegate as AnyObject?
        return edited as? FocusOnAppearTextField
    }

    @Test func renameFromTheMenuOnAnotherPillKeepsOneFieldWithTheKeyboard() async throws {
        let fixture = WorkspaceFixture()
        let workspace = fixture.makeWorkspace(project: Self.project)
        await workspace.environmentLoader.load()
        let terminal = workspace.terminal
        await terminal.activate()
        terminal.newTab()
        #expect(await Poll.until { terminal.panelTabs.count == 2 }, "two tabs")
        let first = try #require(terminal.panelTabs.first)
        let second = try #require(terminal.panelTabs.last)
        terminal.select(id: second.id)
        let panel = TerminalPanelView(viewModel: terminal, drag: TabStripDragHandler(workspace: workspace))
        let window = HostingWindowFactory.makeWindow(with: panel, size: Self.size, appearsKey: true)
        window.orderFront(nil)
        defer {
            window.close()
            workspace.close()
        }
        try? await Task.sleep(for: SnapshotRenderer.settleTime) // Only a pause; a cancelled sleep changes nothing.

        terminal.beginRename(id: first.id)
        var mostFields = 0
        let settled = await Poll.until {
            mostFields = max(mostFields, renameFields(in: window.contentView ?? NSView()).count)
            return editingField(in: window) != nil || terminal.renamingTabID == nil
        }
        #expect(settled)
        try? await Task.sleep(for: SnapshotRenderer.settleTime) // The old pill's fade-out is over by now.
        mostFields = max(mostFields, renameFields(in: window.contentView ?? NSView()).count)

        #expect(terminal.renamingTabID == first.id, "the field is still open")
        #expect(terminal.selectedTabID == first.id)
        let field = try #require(editingField(in: window), "the field has the keyboard")
        #expect(field.window === window)
        #expect(mostFields == 1, "one rename field at a time, seen \(mostFields)")
        #expect(first.customName == nil, "nothing committed before the user typed")
    }
}
