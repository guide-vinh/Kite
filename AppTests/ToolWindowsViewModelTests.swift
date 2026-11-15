@testable import Kite
import Testing

/// The tool windows' IntelliJ-style keys (show and focus / focus / hide and focus the editor), Esc, the sidebar's one
/// column, focus requests and the persisted shown / hidden state.
@MainActor
struct ToolWindowsViewModelTests {
    /// A view model over `store` whose editor focus and terminal focus are recorded / set by the test.
    @MainActor
    private final class Harness {
        let store: FakeSettingsStore
        let toolWindows: ToolWindowsViewModel
        var hasEditorTab = true
        var isTerminalFocused = false
        private(set) var editorFocusCalls = 0

        init(store: FakeSettingsStore = FakeSettingsStore()) {
            self.store = store
            toolWindows = ToolWindowsViewModel(store: store)
            toolWindows.isTerminalFocused = { [weak self] in self?.isTerminalFocused ?? false }
            toolWindows.focusEditor = { [weak self] in
                guard let self else {
                    return false
                }
                editorFocusCalls += 1
                return hasEditorTab
            }
        }
    }

    @Test func everyToolWindowIsShownByDefaultWithFilesInTheSidebar() {
        let toolWindows = Harness().toolWindows
        #expect(toolWindows.isSidebarVisible)
        #expect(toolWindows.isTerminalVisible)
        #expect(toolWindows.sidebarTab == .files)
        #expect(ToolWindow.allCases.filter(toolWindows.isVisible) == [.files, .terminal])
        #expect(toolWindows.focusedToolWindow == nil)
    }

    @Test func keyOfAHiddenToolWindowShowsAndFocusesIt() {
        let harness = Harness()
        let toolWindows = harness.toolWindows
        toolWindows.hide(.terminal)
        #expect(!toolWindows.isVisible(.terminal))
        toolWindows.toggle(.terminal)
        #expect(toolWindows.isVisible(.terminal))
        #expect(toolWindows.focusRequest(for: .terminal) == 1)
        #expect(harness.editorFocusCalls == 0)
    }

    @Test func keyOfAShownUnfocusedToolWindowOnlyFocusesIt() {
        let harness = Harness()
        let toolWindows = harness.toolWindows
        toolWindows.toggle(.files)
        #expect(toolWindows.isVisible(.files))
        #expect(toolWindows.focusRequest(for: .files) == 1)
        toolWindows.updateFocus(.changes, isFocused: true) // Not the shown segment: does not count.
        toolWindows.toggle(.files)
        #expect(toolWindows.isVisible(.files))
        #expect(toolWindows.focusRequest(for: .files) == 2)
        #expect(harness.editorFocusCalls == 0)
    }

    @Test func keyOfTheFocusedToolWindowHidesItAndFocusesTheEditor() {
        let harness = Harness()
        let toolWindows = harness.toolWindows
        toolWindows.updateFocus(.files, isFocused: true)
        #expect(toolWindows.focusedToolWindow == .files)
        toolWindows.toggle(.files)
        #expect(!toolWindows.isSidebarVisible)
        #expect(!toolWindows.isVisible(.files))
        #expect(harness.editorFocusCalls == 1)
        #expect(toolWindows.focusRequest(for: .files) == 0)
        #expect(toolWindows.isTerminalVisible, "the other tool windows stay")
    }

    @Test func terminalKeyWithTerminalFocusHidesThePanel() {
        let harness = Harness()
        harness.isTerminalFocused = true
        #expect(harness.toolWindows.focusedToolWindow == .terminal)
        harness.toolWindows.toggle(.terminal)
        #expect(!harness.toolWindows.isTerminalVisible)
        #expect(harness.editorFocusCalls == 1)
        #expect(harness.toolWindows.focusedToolWindow == nil, "a hidden panel has no focus")
        #expect(harness.toolWindows.isSidebarVisible)
    }

    /// Changes' key while Files is shown and focused selects the Changes segment and focuses it (one column).
    @Test func anotherSidebarToolWindowsKeySwitchesTheSegment() {
        let harness = Harness()
        let toolWindows = harness.toolWindows
        toolWindows.updateFocus(.files, isFocused: true)
        toolWindows.toggle(.changes)
        #expect(toolWindows.sidebarTab == .changes)
        #expect(toolWindows.isVisible(.changes))
        #expect(!toolWindows.isVisible(.files))
        #expect(toolWindows.focusRequest(for: .changes) == 1)
        #expect(toolWindows.focusedToolWindow == nil, "Files' stale focus report does not count once it is not shown")
        #expect(harness.editorFocusCalls == 0)
    }

    @Test func hidingTheSidebarAndShowingItAgainKeepsItsSegment() {
        let toolWindows = Harness().toolWindows
        toolWindows.show(.changes)
        toolWindows.hide(.files) // Not the shown segment: nothing changes.
        #expect(toolWindows.isVisible(.changes))
        toolWindows.hide(.changes)
        #expect(!toolWindows.isSidebarVisible)
        #expect(toolWindows.sidebarTab == .changes)
        toolWindows.toggle(.changes)
        #expect(toolWindows.isVisible(.changes))
    }

    @Test func showAndFocusFocusesEvenWhenAlreadyFocused() {
        let harness = Harness()
        harness.toolWindows.updateFocus(.changes, isFocused: true)
        harness.toolWindows.show(.changes)
        harness.toolWindows.showAndFocus(.changes)
        #expect(harness.toolWindows.isVisible(.changes))
        #expect(harness.toolWindows.focusRequest(for: .changes) == 1)
        #expect(harness.editorFocusCalls == 0)
    }

    @Test func escapeFocusesTheEditorElseTheTerminal() {
        let harness = Harness()
        #expect(harness.toolWindows.returnFocusToEditor())
        #expect(harness.toolWindows.focusRequest(for: .terminal) == 0)
        harness.hasEditorTab = false
        #expect(harness.toolWindows.returnFocusToEditor())
        #expect(harness.toolWindows.focusRequest(for: .terminal) == 1, "no editor tab: the terminal (UX1-03)")
        #expect(harness.editorFocusCalls == 2)
        #expect(harness.toolWindows.isSidebarVisible, "Esc hides nothing")
    }

    /// A view that appears again (a segment switched back) does not take focus for a request it already took.
    @Test func eachFocusRequestIsTakenOnce() {
        let toolWindows = Harness().toolWindows
        #expect(!toolWindows.takeFocusRequest(for: .files))
        toolWindows.requestFocus(.files)
        #expect(toolWindows.takeFocusRequest(for: .files))
        #expect(!toolWindows.takeFocusRequest(for: .files))
        #expect(!toolWindows.takeFocusRequest(for: .changes))
        toolWindows.requestFocus(.files)
        #expect(toolWindows.takeFocusRequest(for: .files))
    }

    @Test func focusReportsOfOtherToolWindowsDoNotClearFocus() {
        let toolWindows = Harness().toolWindows
        toolWindows.updateFocus(.files, isFocused: true)
        toolWindows.updateFocus(.changes, isFocused: false)
        #expect(toolWindows.focusedSidebarToolWindow == .files)
        toolWindows.updateFocus(.files, isFocused: false)
        #expect(toolWindows.focusedSidebarToolWindow == nil)
    }

    @Test func shownStateIsStoredAndReadByTheNextWindow() {
        let harness = Harness()
        harness.toolWindows.show(.changes)
        harness.toolWindows.hide(.changes)
        harness.toolWindows.hide(.terminal)
        #expect(harness.store.value(for: AppSettings.sidebarVisible) == false)
        #expect(harness.store.value(for: AppSettings.sidebarToolWindow) == .changes)
        #expect(harness.store.value(for: AppSettings.terminalVisible) == false)

        let next = ToolWindowsViewModel(store: harness.store)
        #expect(!next.isSidebarVisible)
        #expect(!next.isTerminalVisible)
        #expect(next.sidebarTab == .changes)
        next.toggle(.changes)
        #expect(next.isVisible(.changes))
        #expect(harness.store.value(for: AppSettings.sidebarVisible) == true)
    }
}
