import Foundation
@testable import Kite
import Testing

/// The workspace's tool windows: the sidebar segment shows its tool window, Reveal in File Tree shows Files, Find in
/// Files opens its popup (no tool window), a tab the user opens shows the terminal (the first tab the panel opens by
/// itself does not), and the editor focus the tool windows hand over.
@MainActor
struct ToolWindowsWorkspaceTests {
    private let root = URL(filePath: "/tmp/kite-tool-windows", directoryHint: .isDirectory)

    private func makeWorkspace(sidebarVisible: Bool = true, terminalVisible: Bool = true) -> WorkspaceViewModel {
        let fixture = WorkspaceFixture()
        fixture.store.set(sidebarVisible, for: AppSettings.sidebarVisible)
        fixture.store.set(terminalVisible, for: AppSettings.terminalVisible)
        return fixture.makeWorkspace(project: root)
    }

    @Test func choosingASegmentShowsItsToolWindowWithoutAFocusRequest() {
        let workspace = makeWorkspace(sidebarVisible: false)
        workspace.sidebarTab = .changes
        #expect(workspace.toolWindows.isVisible(.changes))
        #expect(workspace.toolWindows.focusRequest(for: .changes) == 0)
    }

    /// Find in Files is a popup since step 25 round C2: it opens over the window, focused, and a second press keeps
    /// it open and focuses its field again (no toggle); the hidden sidebar stays hidden.
    @Test func findInFilesOpensThePopupAndFocusesItWithoutShowingTheSidebar() {
        let workspace = makeWorkspace(sidebarVisible: false)
        workspace.showFindInFiles()
        #expect(workspace.findPopup.isPresented)
        #expect(workspace.findPopup.focusRequest == 1)
        workspace.showFindInFiles() // Already open: stays open (no toggle), the field is asked to focus again.
        #expect(workspace.findPopup.isPresented)
        #expect(workspace.findPopup.focusRequest == 2)
        #expect(!workspace.toolWindows.isSidebarVisible, "the popup shows no tool window")
    }

    @Test func revealInFileTreeShowsTheHiddenFilesToolWindow() async {
        let workspace = makeWorkspace(sidebarVisible: false)
        workspace.toolWindows.show(.changes)
        workspace.toolWindows.hide(.changes)
        await workspace.revealInTree(root.appending(path: "a.swift"))
        #expect(workspace.toolWindows.isVisible(.files))
    }

    @Test func aTabTheUserOpensShowsAndFocusesTheHiddenTerminal() async {
        let workspace = makeWorkspace(terminalVisible: false)
        await workspace.environmentLoader.load()
        await workspace.terminal.activate()
        #expect(workspace.terminal.tabs.count == 1)
        #expect(!workspace.toolWindows.isTerminalVisible, "the panel's own first tab keeps it hidden")
        workspace.terminal.newTab()
        #expect(workspace.terminal.tabs.count == 2)
        #expect(workspace.toolWindows.isTerminalVisible)
        #expect(workspace.toolWindows.focusRequest(for: .terminal) == 1)
    }

    @Test func toolWindowsReadTheTerminalsFocus() async throws {
        let workspace = makeWorkspace()
        await workspace.environmentLoader.load()
        await workspace.terminal.activate()
        let tab = try #require(workspace.terminal.tabs.first)
        workspace.terminal.updateFocus(tabID: tab.id, isFocused: true)
        #expect(workspace.toolWindows.focusedToolWindow == .terminal)
        workspace.toggleToolWindow(.terminal)
        #expect(!workspace.toolWindows.isTerminalVisible)
    }

    /// Esc and hiding a focused tool window give the active editor tab focus; without an editor tab the keyboard goes
    /// to the shown terminal instead (`focusFallback()`, UX1-03).
    @Test func editorFocusGoesToTheActiveTab() async throws {
        let fixture = WorkspaceFixture()
        let file = root.appending(path: "a.swift")
        fixture.textFiles.setText("a\n", at: file, fingerprint: FakeTextFileService.fingerprint(1))
        let workspace = fixture.makeWorkspace(project: root)
        let terminalRequests = workspace.toolWindows.focusRequest(for: .terminal)
        #expect(workspace.toolWindows.returnFocusToEditor())
        #expect(workspace.toolWindows.focusRequest(for: .terminal) == terminalRequests + 1, "no editor tab: terminal")
        await workspace.editorTabs.open(file, mode: .permanent)
        let buffer = try #require(workspace.editorTabs.activeEditor?.document?.buffer)
        #expect(!buffer.isFocusRequested)
        #expect(workspace.toolWindows.returnFocusToEditor())
        #expect(buffer.isFocusRequested)
    }
}
