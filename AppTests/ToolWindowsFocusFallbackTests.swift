@testable import Kite
import Testing

/// UX1-03: when the keyboard leaves a view with no named new owner it goes to `focusFallback()`: the editor when it has
/// a tab, else the shown terminal, else the shown sidebar tool window. Before the fix, with no editor tab (the usual
/// Claude Code workflow) hiding the focused tool window or Esc in Files / Changes left the keyboard with nobody.
@MainActor
struct ToolWindowsFocusFallbackTests {
    @MainActor
    private final class Harness {
        let toolWindows = ToolWindowsViewModel(store: FakeSettingsStore())
        var hasEditorTab = false
        var isTerminalFocused = false
        private(set) var editorFocusCalls = 0

        init() {
            toolWindows.isTerminalFocused = { [weak self] in self?.isTerminalFocused ?? false }
            toolWindows.focusEditor = { [weak self] in
                guard let self else {
                    return false
                }
                editorFocusCalls += 1
                return hasEditorTab
            }
        }

        func requests(_ toolWindow: ToolWindow) -> Int {
            toolWindows.focusRequest(for: toolWindow)
        }
    }

    @Test func theChainIsEditorThenTerminalThenTheShownSidebarToolWindow() {
        let harness = Harness()
        let toolWindows = harness.toolWindows
        harness.hasEditorTab = true
        #expect(toolWindows.focusFallback() == .editor)
        #expect(harness.requests(.terminal) == 0)

        harness.hasEditorTab = false
        #expect(toolWindows.focusFallback() == .toolWindow(.terminal))
        #expect(harness.requests(.terminal) == 1)

        toolWindows.hide(.terminal)
        toolWindows.show(.changes)
        #expect(toolWindows.focusFallback() == .toolWindow(.changes))
        #expect(harness.requests(.changes) == 1)

        toolWindows.hide(.changes)
        #expect(toolWindows.focusFallback() == nil, "nothing shown: the window keeps the keyboard")
        #expect(harness.editorFocusCalls == 4)
    }

    @Test func hidingTheFocusedFilesWithoutAnEditorTabFocusesTheTerminal() {
        let harness = Harness()
        harness.toolWindows.updateFocus(.files, isFocused: true)
        harness.toolWindows.toggle(.files)
        #expect(!harness.toolWindows.isSidebarVisible)
        #expect(harness.requests(.terminal) == 1, "the keyboard goes to the terminal")
        #expect(harness.requests(.files) == 0)
    }

    @Test func hidingTheFocusedTerminalWithoutAnEditorTabFocusesTheShownSidebarToolWindow() {
        let harness = Harness()
        harness.isTerminalFocused = true
        harness.toolWindows.toggle(.terminal)
        #expect(!harness.toolWindows.isTerminalVisible)
        #expect(harness.requests(.terminal) == 0, "never the panel that was just hidden")
        #expect(harness.requests(.files) == 1)
    }

    @Test(arguments: [ToolWindow.files, .changes])
    func escapeWithoutAnEditorTabFocusesTheTerminal(in toolWindow: ToolWindow) {
        let harness = Harness()
        harness.toolWindows.show(toolWindow)
        harness.toolWindows.updateFocus(toolWindow, isFocused: true)
        #expect(harness.toolWindows.focus(for: toolWindow).escape(), "the key is used")
        #expect(harness.requests(.terminal) == 1)
        #expect(harness.toolWindows.isVisible(toolWindow), "Esc hides nothing")
    }

    @Test func escapeWithNothingElseShownRefocusesTheListItself() {
        let harness = Harness()
        harness.toolWindows.hide(.terminal)
        harness.toolWindows.updateFocus(.files, isFocused: true)
        #expect(harness.toolWindows.returnFocusToEditor())
        #expect(harness.requests(.files) == 1)
    }

    /// Restoring Maximize Terminal whose owner is gone: the fallback, not nobody (the owner was the terminal, and the
    /// restored layout hides it).
    @Test func restoringMaximizeWithItsOwnerGoneUsesTheFallback() {
        let harness = Harness()
        let toolWindows = harness.toolWindows
        toolWindows.hide(.terminal)
        toolWindows.enterMaximized(replacing: TerminalMaximizeSnapshot(
            isSidebarVisible: true, sidebarTab: .changes, isTerminalVisible: false, focusOwner: .terminal
        ))
        toolWindows.restoreLayout()
        #expect(!toolWindows.isTerminalVisible)
        #expect(harness.requests(.changes) == 1)
        #expect(harness.requests(.terminal) == 0)
    }
}
