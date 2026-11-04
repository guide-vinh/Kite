import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Keyboard focus of the tool windows in the real project window (fakes only): the tree, the Changes list and the
/// terminal report focus; the Find in Files popup gives the keyboard back on Esc; a tool window's key focuses it, hides
/// it when it has focus (the editor gets focus), and Esc in the tree returns to the editor. Focus is moved with
/// `makeFirstResponder` and keys go through the window (`NSWindow.sendEvent`): the hosted test app is never the active
/// app, so `NSApp.sendEvent` cannot reach a key window here.
@MainActor
struct ToolWindowsFocusTests {
    /// `kVK_Escape` of `HIToolbox/Events.h`.
    private static let escapeKeyCode: UInt16 = 53

    private func make() async throws -> ToolWindowsWindow {
        let harness = try await ToolWindowsWindow.make(
            sidebarVisible: true, terminalVisible: true, sessions: [FakeTerminalSession(view: FocusableView())],
            gitStatus: SnapshotChanges.status(root: SnapshotProject.root) // Changes rows, so the list exists.
        )
        #expect(await Poll.until { harness.editorFrame() != nil && !harness.workspace.terminal.tabs.isEmpty })
        return harness
    }

    private func firstResponderIsEditor(_ harness: ToolWindowsWindow) -> Bool {
        guard let contentView = harness.window.contentView else {
            return false
        }
        return harness.window.firstResponder === HostedEditor.firstTextView(in: contentView)
    }

    /// The first visible view of `type` (the tree's outline view, the Changes table) under the window's content.
    private func view<T: NSView>(of _: T.Type, in harness: ToolWindowsWindow) -> T? {
        var pending = harness.window.contentView.map { [$0] } ?? []
        while !pending.isEmpty {
            let view = pending.removeFirst()
            if let match = view as? T, !view.isHiddenOrHasHiddenAncestor {
                return match
            }
            pending += view.subviews
        }
        return nil
    }

    private func escape(in window: NSWindow) throws -> NSEvent {
        try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, characters: "\u{1B}",
            charactersIgnoringModifiers: "\u{1B}",
            isARepeat: false, keyCode: Self.escapeKeyCode
        ))
    }

    @Test func filesKeyFocusesTheTreeThenHidesItAndFocusesTheEditor() async throws {
        let harness = try await make()
        let toolWindows = harness.workspace.toolWindows
        harness.workspace.toggleToolWindow(.files) // Shown, not focused: focus only.
        #expect(await Poll.until { toolWindows.focusedToolWindow == .files }, "tree focus reported")
        #expect(harness.window.firstResponder is NSTableView)
        #expect(toolWindows.isSidebarVisible)

        harness.workspace.toggleToolWindow(.files) // Focused: hide, editor focus.
        #expect(!toolWindows.isSidebarVisible)
        #expect(await Poll.until { firstResponderIsEditor(harness) }, "editor focused after hiding Files")
        #expect(toolWindows.focusedToolWindow == nil)

        harness.workspace.toggleToolWindow(.files) // Hidden: show and focus.
        #expect(toolWindows.isSidebarVisible)
        #expect(await Poll.until { toolWindows.focusedToolWindow == .files }, "tree focused again")
        await harness.close()
    }

    @Test func escapeInTheTreeReturnsFocusToTheEditor() async throws {
        let harness = try await make()
        let outline = try #require(view(of: NSTableView.self, in: harness), "the tree's list")
        #expect(harness.window.makeFirstResponder(outline))
        #expect(await Poll.until { harness.workspace.toolWindows.focusedToolWindow == .files })
        try harness.window.sendEvent(escape(in: harness.window))
        #expect(await Poll.until { firstResponderIsEditor(harness) }, "Esc focuses the editor")
        #expect(harness.workspace.toolWindows.isSidebarVisible, "Esc hides nothing")
        await harness.close()
    }

    @Test func changesKeyFocusesTheListAndEscapeReturnsToTheEditor() async throws {
        let harness = try await make()
        #expect(await Poll.until { harness.workspace.git.changedFileCount > 0 }, "the fake status has changes")
        harness.workspace.toggleToolWindow(.changes)
        #expect(harness.workspace.sidebarTab == .changes)
        #expect(await Poll.until { harness.workspace.toolWindows.focusedToolWindow == .changes }, "list focused")
        #expect(harness.window.firstResponder is NSTableView)
        try harness.window.sendEvent(escape(in: harness.window))
        #expect(await Poll.until { firstResponderIsEditor(harness) }, "Esc focuses the editor")
        await harness.close()
    }

    /// Search is a popup since step 25 round C2: Find in Files (⇧⌘F, and ⌘3's item) opens it over the window with its
    /// query field focused; a real Escape key-down closes it and gives the keyboard back to the view that had it —
    /// the editor, or the terminal (not the editor: Esc restores, it does not move focus to the editor).
    @Test(arguments: [false, true])
    func findInFilesFocusesThePopupQueryAndEscapeRestoresThePreviousFocus(fromTerminal: Bool) async throws {
        let harness = try await make()
        let contentView = try #require(harness.window.contentView)
        let previous: NSView = try fromTerminal
            ? #require(harness.workspace.terminal.selectedTab?.hostedView)
            : #require(HostedEditor.firstTextView(in: contentView))
        #expect(harness.window.makeFirstResponder(previous))
        harness.workspace.showFindInFiles()
        #expect(harness.workspace.findPopup.isPresented)
        #expect(await Poll.until { (harness.window.firstResponder as? NSTextView)?.isFieldEditor == true }, "query")
        #expect(harness.workspace.sidebarTab == .files, "no sidebar segment changes")

        try harness.window.sendEvent(RealKeyEvent.keyDown(for: Shortcut(
            key: KeyEquivalent.escape.character,
            modifiers: []
        )))
        #expect(!harness.workspace.findPopup.isPresented, "Esc closes the popup")
        #expect(await Poll.until { harness.window.firstResponder === previous }, "the keyboard is back")
        await harness.close()
    }

    @Test func terminalKeyFocusesTheTerminalThenHidesIt() async throws {
        let harness = try await make()
        let toolWindows = harness.workspace.toolWindows
        let terminalView = try #require(harness.workspace.terminal.selectedTab?.hostedView)
        // The panel's first tab took focus when it opened; start from the editor.
        let editor = try #require(harness.window.contentView.flatMap(HostedEditor.firstTextView(in:)))
        #expect(harness.window.makeFirstResponder(editor))
        #expect(await Poll.until { toolWindows.focusedToolWindow == nil })
        harness.workspace.toggleToolWindow(.terminal) // Shown, not focused: focus only.
        #expect(await Poll.until { harness.window.firstResponder === terminalView }, "terminal focused")
        #expect(await Poll.until { toolWindows.focusedToolWindow == .terminal })

        harness.workspace.toggleToolWindow(.terminal) // Focused: hide, editor focus.
        #expect(!toolWindows.isTerminalVisible)
        #expect(await Poll.until { firstResponderIsEditor(harness) }, "editor focused after hiding the terminal")
        #expect(await Poll.until { terminalView.isHiddenOrHasHiddenAncestor }, "the panel is hidden")
        await harness.close()
    }

    /// Without an editor tab, hiding the focused terminal leaves focus to the window, never to the hidden terminal.
    @Test func hidingTheFocusedTerminalWithoutAnEditorLeavesNoFocusInIt() async throws {
        let harness = try await make()
        await harness.workspace.editorTabs.closeActive()
        #expect(harness.workspace.editorTabs.tabs.isEmpty)
        let terminalView = try #require(harness.workspace.terminal.selectedTab?.hostedView)
        #expect(harness.window.makeFirstResponder(terminalView))
        #expect(await Poll.until { harness.workspace.toolWindows.focusedToolWindow == .terminal })
        harness.workspace.toggleToolWindow(.terminal)
        harness.window.layoutIfNeeded()
        #expect(await Poll.until { harness.window.firstResponder !== terminalView })
        #expect(!harness.workspace.toolWindows.returnFocusToEditor(), "no editor tab: Esc does nothing")
        await harness.close()
    }
}
