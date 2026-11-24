import AppKit
@testable import Kite
import Testing

/// UX1-03 in the real project window (fakes only), with no editor tab open: hiding the focused tool window and Esc in
/// Files or Changes give the keyboard to the terminal (or, with the terminal hidden, to the shown sidebar tool window),
/// never to nobody. Before the fix the first responder fell to `nil` / the window. Keys go through the window
/// (`NSWindow.sendEvent`), as in `ToolWindowsFocusTests`.
@MainActor
@Suite(.serialized)
struct ToolWindowsFocusFallbackWindowTests {
    /// `kVK_Escape` of `HIToolbox/Events.h`.
    private static let escapeKeyCode: UInt16 = 53

    /// The window with Files and the terminal shown and no editor tab.
    private func make() async throws -> ToolWindowsWindow {
        let harness = try await ToolWindowsWindow.make(
            sidebarVisible: true, terminalVisible: true, sessions: [FakeTerminalSession(view: FocusableView())],
            gitStatus: SnapshotChanges.status(root: SnapshotProject.root), files: []
        )
        #expect(await Poll.until { !harness.workspace.terminal.tabs.isEmpty && hasVisibleList(in: harness) })
        #expect(harness.workspace.editorTabs.tabs.isEmpty)
        return harness
    }

    /// The tree's list is on screen (it can take the keyboard).
    private func hasVisibleList(in harness: ToolWindowsWindow) -> Bool {
        harness.window.layoutIfNeeded()
        var pending = harness.window.contentView.map { [$0] } ?? []
        while !pending.isEmpty {
            let view = pending.removeFirst()
            if view is NSTableView, !view.isHiddenOrHasHiddenAncestor {
                return true
            }
            pending += view.subviews
        }
        return false
    }

    private func terminalView(in harness: ToolWindowsWindow) throws -> NSView {
        try #require(harness.workspace.terminal.selectedTab?.hostedView)
    }

    private func hasKeyboard(_ view: NSView, in harness: ToolWindowsWindow) -> Bool {
        harness.window.firstResponder === view
    }

    private func listHasKeyboard(in harness: ToolWindowsWindow) -> Bool {
        harness.window.firstResponder is NSTableView
    }

    private func escape(in window: NSWindow) throws -> NSEvent {
        try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, characters: "\u{1B}",
            charactersIgnoringModifiers: "\u{1B}", isARepeat: false, keyCode: Self.escapeKeyCode
        ))
    }

    /// Focuses `toolWindow`'s list through its key and waits until it holds the keyboard.
    private func focusList(_ toolWindow: ToolWindow, in harness: ToolWindowsWindow) async {
        harness.workspace.toggleToolWindow(toolWindow)
        #expect(await Poll.until { harness.workspace.toolWindows.focusedToolWindow == toolWindow })
        #expect(listHasKeyboard(in: harness))
    }

    @Test func hidingTheFocusedTreeGivesTheKeyboardToTheTerminal() async throws {
        let harness = try await make()
        let terminal = try terminalView(in: harness)
        await focusList(.files, in: harness)
        harness.workspace.toggleToolWindow(.files)
        #expect(!harness.workspace.toolWindows.isSidebarVisible)
        #expect(await Poll.until { hasKeyboard(terminal, in: harness) }, "the terminal, not nobody")
        await harness.close()
    }

    @Test(arguments: [ToolWindow.files, .changes])
    func escapeInAListGivesTheKeyboardToTheTerminal(in toolWindow: ToolWindow) async throws {
        let harness = try await make()
        let terminal = try terminalView(in: harness)
        if toolWindow == .changes {
            #expect(await Poll.until { harness.workspace.git.changedFileCount > 0 }, "Changes has rows")
        }
        await focusList(toolWindow, in: harness)
        try harness.window.sendEvent(escape(in: harness.window))
        #expect(await Poll.until { hasKeyboard(terminal, in: harness) }, "Esc moves the keyboard to the terminal")
        #expect(harness.workspace.toolWindows.isSidebarVisible, "Esc hides nothing")
        await harness.close()
    }

    @Test func hidingTheFocusedTerminalGivesTheKeyboardToTheShownList() async throws {
        let harness = try await make()
        let terminal = try terminalView(in: harness)
        #expect(harness.window.makeFirstResponder(terminal))
        #expect(await Poll.until { harness.workspace.toolWindows.focusedToolWindow == .terminal })
        harness.workspace.toggleToolWindow(.terminal)
        #expect(!harness.workspace.toolWindows.isTerminalVisible)
        #expect(await Poll.until { listHasKeyboard(in: harness) }, "the tree takes the keyboard")
        #expect(harness.window.firstResponder !== terminal)
        await harness.close()
    }
}
