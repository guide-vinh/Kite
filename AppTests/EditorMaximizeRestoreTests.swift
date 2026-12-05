import Foundation
@testable import Kite
import Testing

/// MAXRESTORE: the editor area maximized for its terminal tab (`ToolWindowsViewModel+EditorMaximize`) is remembered per
/// project (`AppSettings.editorMaximizedProjects`) and comes back after a relaunch once the restored terminals are in
/// the strip; with no terminal back it is forgotten and the stored layout shows.
@MainActor
struct EditorMaximizeRestoreTests {
    private static let project = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)
    private static let other = URL(filePath: "/projects/beta", directoryHint: .isDirectory)

    @Test func theRememberedEditorMaximizeRoundTrips() {
        let store = FakeSettingsStore()
        store.set(true, for: AppSettings.sidebarVisible)
        store.set(SidebarTab.changes, for: AppSettings.sidebarToolWindow)
        store.set(false, for: AppSettings.terminalVisible)
        let first = ToolWindowsViewModel(store: store, projectURL: Self.project)
        first.maximizeEditor()
        #expect(store.value(for: AppSettings.editorMaximizedProjects) == [Self.project])
        #expect(store.value(for: AppSettings.terminalMaximizedProjects).isEmpty)

        let second = ToolWindowsViewModel(store: store, projectURL: Self.project)
        var editorFocus = 0
        second.focusEditor = {
            editorFocus += 1
            return true
        }
        #expect(!second.isMaximized, "waits for the restored terminals")
        second.applyRememberedEditorMaximize(hasTerminalTab: true)
        #expect(second.isEditorMaximized)
        #expect(!second.isSidebarVisible && !second.isTerminalVisible)
        #expect(second.maximizeSnapshot == TerminalMaximizeSnapshot(
            isSidebarVisible: true, sidebarTab: .changes, isTerminalVisible: false, focusOwner: nil, pane: .editor
        ))
        #expect(editorFocus == 1)

        second.restoreLayout()
        #expect(second.isSidebarVisible && second.sidebarTab == .changes && !second.isTerminalVisible)
        #expect(store.value(for: AppSettings.editorMaximizedProjects).isEmpty)
        let third = ToolWindowsViewModel(store: store, projectURL: Self.project)
        third.applyRememberedEditorMaximize(hasTerminalTab: true)
        #expect(!third.isMaximized, "restored, so not remembered")
    }

    @Test func withoutATerminalBackItFallsBackAndForgets() {
        let store = FakeSettingsStore()
        store.set(true, for: AppSettings.sidebarVisible)
        store.set([Self.other, Self.project], for: AppSettings.editorMaximizedProjects)
        let toolWindows = ToolWindowsViewModel(store: store, projectURL: Self.project)
        toolWindows.applyRememberedEditorMaximize(hasTerminalTab: false)
        #expect(!toolWindows.isMaximized)
        #expect(toolWindows.isSidebarVisible, "the stored layout")
        #expect(store.value(for: AppSettings.editorMaximizedProjects) == [Self.other], "only this project forgotten")
    }

    @Test func onlyTheFirstSettleActs() {
        let store = FakeSettingsStore()
        store.set([Self.project], for: AppSettings.editorMaximizedProjects)
        let toolWindows = ToolWindowsViewModel(store: store, projectURL: Self.project)
        toolWindows.applyRememberedEditorMaximize(hasTerminalTab: true)
        toolWindows.restoreLayout()
        toolWindows.applyRememberedEditorMaximize(hasTerminalTab: true)
        #expect(!toolWindows.isMaximized, "a later terminal does not maximize again")
    }

    @Test func aProjectIsRememberedForOnePaneAtMost() {
        let store = FakeSettingsStore()
        let toolWindows = ToolWindowsViewModel(store: store, projectURL: Self.project)
        toolWindows.maximizeEditor()
        toolWindows.restoreLayout()
        toolWindows.maximizeTerminal()
        #expect(store.value(for: AppSettings.terminalMaximizedProjects) == [Self.project])
        #expect(store.value(for: AppSettings.editorMaximizedProjects).isEmpty)
        let reopened = ToolWindowsViewModel(store: store, projectURL: Self.project)
        reopened.applyRememberedEditorMaximize(hasTerminalTab: true)
        #expect(reopened.isTerminalMaximized, "the panel's maximize, at once as before")
    }

    @Test func theKeyIsTyped() {
        #expect(AppSettings.editorMaximizedProjects.name == "toolWindows.editorMaximized")
        #expect(AppSettings.editorMaximizedProjects.defaultValue.isEmpty)
    }
}
