import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// FIXBASICS7 (BUGS 3's arrows): a user's click on a tree row gives the tree the keyboard, so → and ← act on the row
/// just clicked; a selection made by the app (reveal, following the editor) leaves the keyboard where it was.
@MainActor
@Suite(.serialized)
struct FileTreeClickFocusHostedTests {
    private func shot() async throws -> BranchSnapshotWindow {
        var options = BranchSnapshotWindow.Options()
        options.sidebarTab = .files
        let shot = try #require(await BranchSnapshotWindow(options))
        shot.window.makeKeyAndOrderFront(nil)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        return shot
    }

    /// Another view holds the keyboard first (the terminal or the editor in the app), as before a click in the tree.
    private func giveKeyboardElsewhere(in window: NSWindow) throws -> NSTextView {
        let other = NSTextView(frame: NSRect(x: 0, y: 0, width: 40, height: 20))
        let content = try #require(window.contentView)
        content.addSubview(other)
        #expect(window.makeFirstResponder(other), "the other view has the keyboard")
        return other
    }

    /// The outline itself, not a row's cell view: only the outline takes → and ← (a cell's hosting view does not).
    private func hasKeyboard(_ outline: NSOutlineView, in window: NSWindow) -> Bool {
        window.firstResponder === outline
    }

    private func responderName(_ window: NSWindow) -> String {
        window.firstResponder.map { String(describing: type(of: $0)) } ?? "none"
    }

    @Test func aClickOnARowGivesTheTreeTheKeyboard() async throws {
        let shot = try await shot()
        let outline = try #require(FirstClickProbe.view(of: NSOutlineView.self, under: shot.window.contentView))
        let rows = shot.workspace.tree.rows
        try #require(rows.count > 1)
        _ = try giveKeyboardElsewhere(in: shot.window)
        try FirstClickProbe.click(at: FirstClickProbe.centre(ofRow: 1, in: outline), in: shot.window)
        #expect(await Poll.until(timeout: .seconds(2)) { shot.workspace.selection == rows[1].node.url }, "row selected")
        #expect(
            await Poll.until(timeout: .seconds(2)) { hasKeyboard(outline, in: shot.window) },
            "the tree has the keyboard, not \(responderName(shot.window))"
        )
        await shot.close()
    }

    @Test func aSelectionByTheAppLeavesTheKeyboardWhereItWas() async throws {
        let shot = try await shot()
        let outline = try #require(FirstClickProbe.view(of: NSOutlineView.self, under: shot.window.contentView))
        let rows = shot.workspace.tree.rows
        try #require(rows.count > 1)
        let other = try giveKeyboardElsewhere(in: shot.window)
        await shot.workspace.revealInTree(rows[1].node.url)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(shot.window.firstResponder === other, "a selection by the app does not take the keyboard")
        #expect(!hasKeyboard(outline, in: shot.window))
        await shot.close()
    }
}
