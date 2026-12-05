import Foundation
@testable import Kite
import Testing

/// live0110 item 6: the editor area maximized while its active tab is a terminal
/// (`ToolWindowsViewModel+EditorMaximize`):
/// the sidebar and the terminal panel hide, the same toggle restores the exact layout and writes none of the shown /
/// hidden keys; Maximize Terminal's key maximizes the editor area when the acting terminal is its active tab.
@MainActor
struct EditorMaximizeTests {
    private static let project = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)

    @Test(arguments: [(true, true), (true, false), (false, true), (false, false)])
    func theToggleRestoresTheExactLayout(sidebar: Bool, terminal: Bool) {
        let store = FakeSettingsStore()
        store.set(sidebar, for: AppSettings.sidebarVisible)
        store.set(SidebarTab.changes, for: AppSettings.sidebarToolWindow)
        store.set(terminal, for: AppSettings.terminalVisible)
        let toolWindows = ToolWindowsViewModel(store: store, projectURL: Self.project)
        var editorFocus = 0
        toolWindows.focusEditor = {
            editorFocus += 1
            return true
        }
        store.removeAll()

        toolWindows.toggleEditorMaximized()
        #expect(toolWindows.isEditorMaximized && toolWindows.isMaximized && !toolWindows.isTerminalMaximized)
        #expect(!toolWindows.isSidebarVisible && !toolWindows.isTerminalVisible)
        #expect(editorFocus == 1, "the editor's terminal takes the keyboard")

        toolWindows.toggleEditorMaximized()
        #expect(!toolWindows.isMaximized)
        #expect(toolWindows.isSidebarVisible == sidebar && toolWindows.isTerminalVisible == terminal)
        #expect(toolWindows.sidebarTab == .changes)
        #expect(!store.hasValue(for: AppSettings.sidebarVisible) && !store.hasValue(for: AppSettings.terminalVisible))
        #expect(store.value(for: AppSettings.terminalMaximizedProjects).isEmpty, "not the panel's maximize")
        #expect(store.value(for: AppSettings.editorMaximizedProjects).isEmpty, "restored: forgotten (MAXRESTORE)")
    }

    @Test func aToolWindowRestoresTheLayoutFirst() {
        let store = FakeSettingsStore()
        let toolWindows = ToolWindowsViewModel(store: store, projectURL: Self.project)
        toolWindows.toggleEditorMaximized()
        toolWindows.show(.terminal)
        #expect(!toolWindows.isMaximized)
        #expect(toolWindows.isTerminalVisible)
        toolWindows.toggleEditorMaximized()
        toolWindows.revealEditorArea()
        #expect(toolWindows.isEditorMaximized, "showing an editor-area terminal keeps the editor area maximized")
    }

    @Test func theKeyMaximizesTheEditorAreaForItsTerminalElseThePanel() async throws {
        let fixture = WorkspaceFixture()
        let workspace = fixture.makeWorkspace(project: Self.project)
        await workspace.environmentLoader.load()
        await workspace.terminal.activate()
        workspace.terminal.newTab()
        await workspace.terminal.pendingNewTab?.value
        defer { workspace.close() }
        let tab = try #require(workspace.terminal.tabs.first)

        workspace.toggleMaximizeForActingTerminal()
        #expect(await Poll.until { workspace.toolWindows.isTerminalMaximized }, "a panel terminal: the panel")
        workspace.toggleMaximizeForActingTerminal()
        #expect(await Poll.until { !workspace.toolWindows.isMaximized })

        await workspace.moveTerminalToEditorArea(tab.id)?.value
        workspace.terminal.updateFocus(tabID: tab.id, isFocused: true)
        workspace.toggleMaximizeForActingTerminal()
        #expect(await Poll.until { workspace.toolWindows.isEditorMaximized }, "the editor area's terminal")
        #expect(!workspace.toolWindows.isTerminalVisible)
        workspace.toggleMaximizeForActingTerminal()
        #expect(await Poll.until { !workspace.toolWindows.isMaximized })
        #expect(workspace.toolWindows.isTerminalVisible)
    }
}
