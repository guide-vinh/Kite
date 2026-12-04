import CoreKit
import Foundation
@testable import Kite
import Testing

/// TERMTAB in the workspace: Command History's insert, Send to Coordinator… and Run Again follow the terminal the user
/// focused last, in the panel or the editor area (`TerminalTabsViewModel.actingTab`), and the keyboard goes to that
/// terminal where it is shown. Fakes only: no shell starts.
@MainActor
struct WorkspaceActingTerminalTests {
    private static let project = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)

    /// Two tabs: the first moved to the editor area (its active tab) and focused; the second the panel's selection.
    private func split(
        _ fixture: WorkspaceFixture
    ) async throws -> (WorkspaceViewModel, top: TerminalTab, panel: TerminalTab) {
        let workspace = fixture.makeWorkspace(project: Self.project)
        await workspace.environmentLoader.load()
        await workspace.terminal.activate()
        workspace.terminal.newTab()
        let top = try #require(workspace.terminal.tabs.first)
        let panel = try #require(workspace.terminal.tabs.last)
        await workspace.moveTerminalToEditorArea(top.id)?.value
        workspace.terminal.updateFocus(tabID: top.id, isFocused: true)
        return (workspace, top, panel)
    }

    private func session(_ tab: TerminalTab) -> FakeTerminalSession? {
        tab.session as? FakeTerminalSession
    }

    @Test func commandHistoryInsertsIntoTheTopTerminalFocusedLast() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, top, panel) = try await split(fixture)
        defer { workspace.close() }
        let panelFocus = workspace.toolWindows.focusRequest(for: .terminal)
        let topFocus = workspace.editorTabs.terminalFocusRequest.count

        workspace.insertFromHistory("make build")
        #expect(session(top)?.insertedTexts == ["make build"])
        #expect(session(panel)?.insertedTexts == [])
        #expect(workspace.editorTabs.terminalFocusRequest.count == topFocus + 1, "the top terminal takes the keyboard")
        #expect(workspace.toolWindows.focusRequest(for: .terminal) == panelFocus, "the panel does not")
    }

    @Test func commandHistoryInsertsIntoThePanelTabWhenItWasFocusedLast() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, top, panel) = try await split(fixture)
        defer { workspace.close() }
        workspace.terminal.updateFocus(tabID: panel.id, isFocused: true)
        let panelFocus = workspace.toolWindows.focusRequest(for: .terminal)

        workspace.insertFromHistory("ls")
        #expect(session(panel)?.insertedTexts == ["ls"])
        #expect(session(top)?.insertedTexts == [])
        #expect(workspace.toolWindows.focusRequest(for: .terminal) == panelFocus + 1)
    }

    @Test func commandHistoryLeavesTheHiddenPanelHiddenForATopTerminal() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, top, _) = try await split(fixture)
        defer { workspace.close() }
        workspace.toolWindows.hide(.terminal)
        workspace.showCommandHistory()
        #expect(!workspace.toolWindows.isTerminalVisible, "the acting terminal is in the editor area")
        #expect(workspace.commandHistory.isPresented)
        #expect(workspace.terminal.actingTab === top)
    }

    @Test func sendToCoordinatorTargetsTheActingTab() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, top, panel) = try await split(fixture)
        defer { workspace.close() }
        #expect(TerminalCommands.coordinatorTarget(of: workspace)?.tab == top.id)
        workspace.terminal.updateFocus(tabID: panel.id, isFocused: true)
        #expect(TerminalCommands.coordinatorTarget(of: workspace)?.tab == panel.id)
        #expect(TerminalCommands.coordinatorTarget(of: nil) == nil)
    }

    @Test func focusTerminalActivatesATopTerminalInTheEditorArea() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, top, panel) = try await split(fixture)
        defer { workspace.close() }
        await workspace.moveTerminalToEditorArea(panel.id)?.value
        let topStripTab = try #require(workspace.editorTabs.tab(forTerminal: top.id))
        #expect(workspace.editorTabs.activeTabID != topStripTab.id)
        let panelFocus = workspace.toolWindows.focusRequest(for: .terminal)

        workspace.focusTerminal(top.id)
        #expect(await Poll.until { workspace.editorTabs.activeTabID == topStripTab.id })
        #expect(workspace.terminal.editorAreaActiveTabID == top.id)
        #expect(workspace.toolWindows.focusRequest(for: .terminal) == panelFocus, "the panel does not take it")
    }
}
