import Foundation
@testable import Kite
import Testing

/// Maximize Terminal's state (`ToolWindowsViewModel+Maximize`, brief 42 A): every layout it replaces comes back
/// exactly,
/// with its focus owner; the shown / hidden keys are never written by it; the project is remembered across relaunch;
/// tool window keys and sidebar shows restore the layout first.
@MainActor
struct TerminalMaximizeViewModelTests {
    private static let project = URL(filePath: "/tmp/kite-maximize/Lumen", directoryHint: .isDirectory)
    private static let otherProject = URL(filePath: "/tmp/kite-maximize/Harbor", directoryHint: .isDirectory)

    /// A view model over a store holding the given layout; the editor's and the terminal's focus are recorded / set by
    /// the test.
    @MainActor
    private final class Harness {
        let store = FakeSettingsStore()
        let toolWindows: ToolWindowsViewModel
        var hasEditorTab = true
        var isTerminalFocused = false
        private(set) var editorFocusCalls = 0

        init(
            sidebarVisible: Bool = true, tab: SidebarTab = .files, terminalVisible: Bool = true,
            maximizedProjects: [URL] = [], project: URL = TerminalMaximizeViewModelTests.project
        ) {
            store.set(sidebarVisible, for: AppSettings.sidebarVisible)
            store.set(tab, for: AppSettings.sidebarToolWindow)
            store.set(terminalVisible, for: AppSettings.terminalVisible)
            store.set(maximizedProjects, for: AppSettings.terminalMaximizedProjects)
            toolWindows = ToolWindowsViewModel(store: store, projectURL: project)
            toolWindows.isTerminalFocused = { [weak self] in self?.isTerminalFocused ?? false }
            toolWindows.focusEditor = { [weak self] in
                guard let self else {
                    return false
                }
                editorFocusCalls += 1
                return hasEditorTab
            }
        }

        /// Whether any of the shown / hidden keys has been written since `store.removeAll()`.
        var wroteLayoutKeys: Bool {
            store.hasValue(for: AppSettings.sidebarVisible) || store.hasValue(for: AppSettings.sidebarToolWindow)
                || store.hasValue(for: AppSettings.terminalVisible)
        }

        var maximizedProjects: [URL] {
            store.value(for: AppSettings.terminalMaximizedProjects)
        }

        /// Gives `owner` keyboard focus (`nil`: the editor, i.e. no tool window).
        func focus(_ owner: ToolWindow?) {
            switch owner {
            case .terminal: isTerminalFocused = true
            case let .some(sidebar): toolWindows.updateFocus(sidebar, isFocused: true)
            case nil: break
            }
        }
    }

    /// One layout to maximize from.
    struct MaximizeCase: Sendable, CustomTestStringConvertible {
        let sidebarVisible: Bool
        let tab: SidebarTab
        let terminalVisible: Bool
        /// `nil`: the editor has focus.
        let focusOwner: ToolWindow?

        var testDescription: String {
            let owner = focusOwner.map { "\($0)" } ?? "editor"
            return "sidebar \(sidebarVisible) \(tab), terminal \(terminalVisible), focus \(owner)"
        }

        /// Every combination of sidebar shown / hidden, segment and terminal shown / hidden, with each focus owner that
        /// layout allows (the editor, the shown segment, the shown terminal).
        static let all: [MaximizeCase] = [true, false].flatMap { sidebar in
            SidebarTab.allCases.flatMap { tab in
                [true, false].flatMap { terminal in
                    var owners: [ToolWindow?] = [nil]
                    if sidebar {
                        owners.append(ToolWindow(sidebarTab: tab))
                    }
                    if terminal {
                        owners.append(.terminal)
                    }
                    return owners.map {
                        MaximizeCase(sidebarVisible: sidebar, tab: tab, terminalVisible: terminal, focusOwner: $0)
                    }
                }
            }
        }
    }

    @Test(arguments: MaximizeCase.all)
    func toggleSavesAndRestoresTheLayoutExactly(layout: MaximizeCase) {
        let harness = Harness(
            sidebarVisible: layout.sidebarVisible, tab: layout.tab, terminalVisible: layout.terminalVisible
        )
        let toolWindows = harness.toolWindows
        harness.focus(layout.focusOwner)
        harness.store.removeAll()

        toolWindows.toggleTerminalMaximized()
        #expect(toolWindows.isTerminalMaximized)
        #expect(!toolWindows.isSidebarVisible)
        #expect(toolWindows.isTerminalVisible)
        #expect(ToolWindow.allCases.filter(toolWindows.isVisible) == [.terminal])
        #expect(toolWindows.maximizeSnapshot == TerminalMaximizeSnapshot(
            isSidebarVisible: layout.sidebarVisible, sidebarTab: layout.tab,
            isTerminalVisible: layout.terminalVisible, focusOwner: layout.focusOwner
        ))
        #expect(toolWindows.focusRequest(for: .terminal) == 1, "the active terminal tab is asked for focus")
        #expect(!harness.wroteLayoutKeys, "maximizing writes no shown / hidden key")
        #expect(harness.maximizedProjects == [Self.project])

        harness.isTerminalFocused = true // The terminal took focus while maximized.
        toolWindows.toggleTerminalMaximized()
        #expect(!toolWindows.isTerminalMaximized)
        #expect(toolWindows.isSidebarVisible == layout.sidebarVisible)
        #expect(toolWindows.sidebarTab == layout.tab)
        #expect(toolWindows.isTerminalVisible == layout.terminalVisible)
        #expect(!harness.wroteLayoutKeys, "restoring writes no shown / hidden key either")
        #expect(harness.maximizedProjects.isEmpty)
        expectFocusRestored(to: layout.focusOwner, harness)
    }

    private func expectFocusRestored(to owner: ToolWindow?, _ harness: Harness) {
        let toolWindows = harness.toolWindows
        switch owner {
        case .terminal:
            #expect(toolWindows.focusRequest(for: .terminal) == 2)
            #expect(harness.editorFocusCalls == 0)
        case let .some(sidebar):
            #expect(toolWindows.focusRequest(for: sidebar) == 1)
            #expect(toolWindows.focusRequest(for: .terminal) == 1)
        case nil:
            #expect(harness.editorFocusCalls == 1, "the editor gets its focus back")
            #expect(toolWindows.focusRequest(for: .terminal) == 1)
        }
    }

    /// The editor had focus but its last tab closed while maximized: focus goes to the terminal.
    @Test func restoringWithTheEditorGoneFocusesTheTerminal() {
        let harness = Harness()
        harness.toolWindows.maximizeTerminal()
        harness.hasEditorTab = false
        harness.toolWindows.restoreLayout()
        #expect(harness.editorFocusCalls == 1)
        #expect(harness.toolWindows.focusRequest(for: .terminal) == 2)
    }

    @Test func maximizingTwiceKeepsTheFirstSnapshot() {
        let harness = Harness(sidebarVisible: true, tab: .changes)
        harness.toolWindows.maximizeTerminal()
        let snapshot = harness.toolWindows.maximizeSnapshot
        harness.toolWindows.maximizeTerminal()
        #expect(harness.toolWindows.maximizeSnapshot == snapshot)
        #expect(snapshot?.isSidebarVisible == true)
        #expect(harness.toolWindows.focusRequest(for: .terminal) == 1)
    }

    @Test func aRememberedProjectOpensMaximizedOverTheStoredLayout() {
        let harness = Harness(
            sidebarVisible: true, tab: .changes, terminalVisible: false, maximizedProjects: [Self.project]
        )
        let toolWindows = harness.toolWindows
        #expect(toolWindows.isTerminalMaximized)
        #expect(toolWindows.isTerminalVisible)
        #expect(!toolWindows.isSidebarVisible)
        #expect(toolWindows.maximizeSnapshot == TerminalMaximizeSnapshot(
            isSidebarVisible: true, sidebarTab: .changes, isTerminalVisible: false, focusOwner: .terminal
        ))
        #expect(toolWindows.focusRequest(for: .terminal) == 1)
        toolWindows.restoreLayout()
        #expect(toolWindows.isSidebarVisible && toolWindows.sidebarTab == .changes && !toolWindows.isTerminalVisible)
        #expect(harness.maximizedProjects.isEmpty)
    }

    @Test func onlyTheListedProjectOpensMaximized() {
        let other = Harness(maximizedProjects: [Self.project], project: Self.otherProject)
        #expect(!other.toolWindows.isTerminalMaximized)
        other.toolWindows.maximizeTerminal()
        #expect(other.maximizedProjects == [Self.project, Self.otherProject])
        other.toolWindows.restoreLayout()
        #expect(other.maximizedProjects == [Self.project], "restoring removes only this window's project")
    }

    @Test func aWindowWithoutAProjectRemembersNothing() {
        let store = FakeSettingsStore()
        let toolWindows = ToolWindowsViewModel(store: store)
        toolWindows.maximizeTerminal()
        #expect(toolWindows.isTerminalMaximized)
        #expect(!store.hasValue(for: AppSettings.terminalMaximizedProjects))
    }

    @Test(arguments: [ToolWindow.files, .changes])
    func aSidebarToolWindowKeyRestoresThenShowsAndFocusesIt(toolWindow: ToolWindow) {
        let harness = Harness(sidebarVisible: false, tab: .files, terminalVisible: true)
        harness.toolWindows.maximizeTerminal()
        harness.toolWindows.toggle(toolWindow)
        #expect(!harness.toolWindows.isTerminalMaximized)
        #expect(harness.toolWindows.isVisible(toolWindow))
        #expect(harness.toolWindows.focusRequest(for: toolWindow) == 1)
        #expect(harness.toolWindows.isTerminalVisible)
        #expect(harness.maximizedProjects.isEmpty)
    }

    /// The Terminal key while maximized restores and keeps focus in the terminal, even when the restored layout had the
    /// terminal hidden (it is shown, not hidden).
    @Test(arguments: [true, false])
    func theTerminalKeyRestoresAndKeepsTheTerminal(terminalVisible: Bool) {
        let harness = Harness(sidebarVisible: true, terminalVisible: terminalVisible)
        harness.toolWindows.maximizeTerminal()
        harness.isTerminalFocused = true
        harness.toolWindows.toggle(.terminal)
        #expect(!harness.toolWindows.isTerminalMaximized)
        #expect(harness.toolWindows.isTerminalVisible)
        #expect(harness.toolWindows.isSidebarVisible)
        #expect(harness.toolWindows.focusRequest(for: .terminal) == 2)
        #expect(harness.editorFocusCalls == 0)
    }

    @Test func showingASidebarToolWindowRestoresFirst() {
        let harness = Harness(sidebarVisible: true, tab: .files)
        harness.toolWindows.maximizeTerminal()
        harness.toolWindows.show(.changes) // A segment click, Reveal in File Tree, Git > Commit…
        #expect(!harness.toolWindows.isTerminalMaximized)
        #expect(harness.toolWindows.isVisible(.changes))
        #expect(harness.toolWindows.focusRequest(for: .changes) == 0, "show moves no focus")
    }

    /// The terminal is shown already: a new tab (⌘T) shows and focuses it and the window stays maximized.
    @Test func showingTheTerminalKeepsTheMaximize() {
        let harness = Harness()
        harness.toolWindows.maximizeTerminal()
        harness.toolWindows.show(.terminal)
        harness.toolWindows.showAndFocus(.terminal)
        #expect(harness.toolWindows.isTerminalMaximized)
        #expect(harness.toolWindows.focusRequest(for: .terminal) == 2)
    }

    @Test func restoringWhenNotMaximizedChangesNothing() {
        let harness = Harness(sidebarVisible: false)
        harness.store.removeAll()
        harness.toolWindows.restoreLayout()
        #expect(!harness.toolWindows.isSidebarVisible)
        #expect(harness.editorFocusCalls == 0)
        #expect(!harness.store.hasValue(for: AppSettings.terminalMaximizedProjects))
    }

    @Test func theKeyIsTyped() {
        #expect(AppSettings.terminalMaximizedProjects.name == "toolWindows.terminalMaximized")
        #expect(AppSettings.terminalMaximizedProjects.defaultValue.isEmpty)
    }
}
