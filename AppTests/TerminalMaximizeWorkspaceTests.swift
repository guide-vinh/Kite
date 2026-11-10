import Foundation
@testable import Kite
import Testing

/// Maximize Terminal in a workspace (brief 42 A item 9, 11): nothing opens hidden. Each choke point that shows
/// something in a hidden area restores the layout first and then acts: the editor-open path (`select(_:)`, through
/// which Quick Open, Recent Files, Find in Files results, Search Everywhere and terminal file links go), opening a file
/// permanently, a change's diff, Go to Line, the branch popup, the Search tool window key, Git > Commit…, the discard
/// card, Reveal in File Tree. Closing the last terminal tab keeps the maximize.
@MainActor
struct TerminalMaximizeWorkspaceTests {
    private let root = URL(filePath: "/tmp/kite-maximize-workspace", directoryHint: .isDirectory)

    private func makeWorkspace(_ fixture: WorkspaceFixture = WorkspaceFixture()) -> WorkspaceViewModel {
        fixture.store.set(true, for: AppSettings.sidebarVisible)
        fixture.store.set(true, for: AppSettings.terminalVisible)
        let workspace = fixture.makeWorkspace(project: root)
        workspace.toggleTerminalMaximized()
        return workspace
    }

    private func file(_ name: String, in fixture: WorkspaceFixture) -> URL {
        let url = root.appending(path: name)
        fixture.textFiles.setText("one\ntwo\nthree\n", at: url, fingerprint: FakeTextFileService.fingerprint(1))
        return url
    }

    private func expectRestored(_ workspace: WorkspaceViewModel, _ comment: Comment) {
        #expect(!workspace.toolWindows.isTerminalMaximized, comment)
        #expect(workspace.toolWindows.isSidebarVisible, comment)
    }

    @Test func theToggleMaximizesAndRestores() {
        let workspace = makeWorkspace()
        #expect(workspace.toolWindows.isTerminalMaximized)
        #expect(workspace.services.settings
            .value(for: AppSettings.terminalMaximizedProjects) == [workspace.project.url])
        workspace.toggleTerminalMaximized()
        expectRestored(workspace, "toggled back")
        #expect(workspace.services.settings.value(for: AppSettings.terminalMaximizedProjects).isEmpty)
    }

    /// Maximizing moves the keyboard to the terminal: like a tool window key it closes the open card first.
    @Test func maximizingClosesTheOpenCard() {
        let fixture = WorkspaceFixture()
        let workspace = fixture.makeWorkspace(project: root)
        workspace.showFindInFiles()
        #expect(workspace.findPopup.isPresented)
        workspace.toggleTerminalMaximized()
        #expect(workspace.toolWindows.isTerminalMaximized)
        #expect(!workspace.findPopup.isPresented)
    }

    /// The editor-open choke point, and the file it opens.
    @Test func selectingAFileRestoresThenOpensIt() async {
        let fixture = WorkspaceFixture()
        let workspace = makeWorkspace(fixture)
        let url = file("a.swift", in: fixture)
        await workspace.select(url).value
        expectRestored(workspace, "select")
        #expect(workspace.editorTabs.activeTab?.url == url)
    }

    @Test func clearingTheSelectionKeepsTheMaximize() async {
        let workspace = makeWorkspace()
        await workspace.select(nil).value
        #expect(workspace.toolWindows.isTerminalMaximized)
    }

    @Test func quickOpenRestoresThenOpensTheFile() async throws {
        let fixture = WorkspaceFixture()
        let workspace = makeWorkspace(fixture)
        let url = file("b.swift", in: fixture)
        let open = try #require(workspace.quickOpen.onOpenFile)
        open(url)
        expectRestored(workspace, "Quick Open")
        await workspace.lastSelectTask?.value
        #expect(workspace.editorTabs.activeTab?.url == url)
    }

    @Test func aFindInFilesResultRestoresThenOpensTheFileAtItsLine() async throws {
        let fixture = WorkspaceFixture()
        let workspace = makeWorkspace(fixture)
        let url = file("c.swift", in: fixture)
        let open = try #require(workspace.findInFiles.onOpen)
        open(url, 2, 1, 3)
        expectRestored(workspace, "Find in Files result")
        let opened = await Poll.until { workspace.editorTabs.activeTab?.url == url }
        #expect(opened)
    }

    @Test func openingAFilePermanentlyRestoresFirst() async {
        let fixture = WorkspaceFixture()
        let workspace = makeWorkspace(fixture)
        let url = file("d.swift", in: fixture)
        await workspace.openPermanently(url).value
        expectRestored(workspace, "open permanently")
        #expect(workspace.editorTabs.activeTab?.url == url)
    }

    @Test func aChangesDiffRestoresFirst() async {
        let workspace = makeWorkspace()
        let row = GitChangeRow(change: GitStatusFactory.change("e.swift"), section: .unstaged)
        let task = workspace.openDiff(of: row, repository: root, pinned: false)
        expectRestored(workspace, "diff")
        await task.value
    }

    @Test func revealInFileTreeRestoresAndShowsFiles() async {
        let fixture = WorkspaceFixture()
        fixture.store.set(SidebarTab.changes, for: AppSettings.sidebarToolWindow)
        let workspace = makeWorkspace(fixture)
        await workspace.revealInTree(root.appending(path: "a.swift"))
        expectRestored(workspace, "reveal")
        #expect(workspace.toolWindows.isVisible(.files))
    }

    @Test func goToLineRestoresThenShowsItsCard() async {
        let fixture = WorkspaceFixture()
        let url = file("f.swift", in: fixture)
        let workspace = fixture.makeWorkspace(project: root)
        await workspace.editorTabs.open(url, mode: .permanent)
        workspace.toggleTerminalMaximized()
        workspace.showGoToLine()
        expectRestored(workspace, "Go to Line")
        #expect(workspace.goToLine.isPresented)
    }

    /// The popup itself needs a git status to open (`BranchPopupFixture` covers that); here the restore before it and
    /// the opener's own work (it closes the other cards) are checked.
    @Test func theBranchPopupRestoresFirst() {
        let workspace = makeWorkspace()
        workspace.quickOpen.present(.recentFiles)
        workspace.toggleBranches()
        expectRestored(workspace, "branches")
        #expect(!workspace.quickOpen.isPresented, "the opener ran after restoring")
    }

    /// ⌘3 (View > Tool Windows > Search) is a tool window key: it restores, then opens the Find in Files popup.
    @Test func theSearchToolWindowKeyRestoresThenOpensThePopup() {
        let workspace = makeWorkspace()
        workspace.showSearchToolWindow()
        expectRestored(workspace, "Search key")
        #expect(workspace.findPopup.isPresented)
    }

    /// Edit > Find in Files… keeps the maximize: its popup is centred over the window, and a result restores.
    @Test func findInFilesKeepsTheMaximize() {
        let workspace = makeWorkspace()
        workspace.showFindInFiles()
        #expect(workspace.toolWindows.isTerminalMaximized)
        #expect(workspace.findPopup.isPresented)
    }

    @Test func gitCommitRestoresAndShowsChanges() {
        let workspace = makeWorkspace()
        workspace.showCommitField()
        expectRestored(workspace, "commit field")
        #expect(workspace.toolWindows.isVisible(.changes))
    }

    @Test func theDiscardCardRestoresFirst() {
        let workspace = makeWorkspace()
        #expect(workspace.makeRoomForDiscardCard())
        expectRestored(workspace, "discard card")
    }

    @Test(arguments: ToolWindow.allCases)
    func everyToolWindowKeyRestores(toolWindow: ToolWindow) {
        let workspace = makeWorkspace()
        workspace.toggleToolWindow(toolWindow)
        expectRestored(workspace, "\(toolWindow)")
        #expect(workspace.toolWindows.isVisible(toolWindow))
    }

    /// Closing the last terminal tab keeps the maximize: the panel shows its empty state with its New Tab button.
    @Test func closingTheLastTerminalTabKeepsTheMaximize() async throws {
        let workspace = makeWorkspace()
        await workspace.environmentLoader.load()
        await workspace.terminal.activate()
        let tab = try #require(workspace.terminal.tabs.first)
        workspace.terminal.closeTab(id: tab.id)
        #expect(workspace.terminal.tabs.isEmpty)
        #expect(workspace.toolWindows.isTerminalMaximized)
        #expect(workspace.toolWindows.isTerminalVisible)
    }

    /// A new workspace for a remembered project opens maximized (relaunch).
    @Test func aRememberedProjectOpensMaximized() {
        let fixture = WorkspaceFixture()
        let first = fixture.makeWorkspace(project: root)
        first.toggleTerminalMaximized()
        let reopened = fixture.makeWorkspace(project: root)
        #expect(reopened.toolWindows.isTerminalMaximized)
        #expect(reopened.toolWindows.focusRequest(for: .terminal) == 1)
    }
}
