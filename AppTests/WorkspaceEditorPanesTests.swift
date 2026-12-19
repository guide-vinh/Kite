import CoreKit
import Foundation
@testable import Kite
import Testing

/// SPLIT in the workspace (scenarios A3, A13–A15, B1, B6, C5, C11–C12 of docs/slp/handoff/work/split/SCENARIOS.md):
/// a panel pill dropped on the editor area's edge splits with the same session, ⌘\ and the pane keys, terminals in
/// either pane and back in their pane after a relaunch, a terminal shown in the unfocused pane is in view for the bell,
/// and a closed terminal un-splits its pane.
@MainActor
struct WorkspaceEditorPanesTests {
    private static let project = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)
    private static let readme = project.appending(path: "README.md")
    private static let notes = project.appending(path: "notes.txt")

    /// A workspace whose terminal remembers its tabs in `fixture.store`, with `count` tabs and two files to open.
    private func launch(_ fixture: WorkspaceFixture, tabs count: Int = 2) async -> WorkspaceViewModel {
        fixture.textFiles.setText("hello\n", at: Self.readme, fingerprint: FakeTextFileService.fingerprint(1))
        fixture.textFiles.setText("notes\n", at: Self.notes, fingerprint: FakeTextFileService.fingerprint(2))
        let loader = ShellEnvironmentLoader(provider: fixture.provider)
        let terminal = TerminalTabsViewModel(
            loader: loader, sessionProvider: fixture.sessionProvider,
            appearance: AppearanceSettingsViewModel(store: fixture.store, appearanceApplier: FakeAppearanceApplier()),
            projectRoot: Self.project, logger: WorkspaceFixture.logger, aiSession: .inert(settings: fixture.store),
            memory: TerminalTabsMemory(
                store: fixture.store, folderExists: { _ in true }, folderReadTimeout: .seconds(1)
            )
        )
        let workspace = fixture.makeWorkspace(project: Self.project, loader: loader, terminal: terminal)
        await workspace.environmentLoader.load()
        await workspace.terminal.activate()
        while workspace.terminal.tabs.count < count {
            workspace.terminal.newTab()
        }
        return workspace
    }

    private func names(_ workspace: WorkspaceViewModel, _ pane: EditorPane) -> [String] {
        workspace.editorTabs.tabs(in: pane).map { $0.terminal?.customName ?? $0.url.lastPathComponent }
    }

    private func openFiles(_ workspace: WorkspaceViewModel) async {
        await workspace.editorTabs.open(Self.readme, mode: .permanent)
        await workspace.editorTabs.open(Self.notes, mode: .permanent)
    }

    private func name(_ workspace: WorkspaceViewModel, _ names: [String]) {
        for (tab, name) in zip(workspace.terminal.tabs, names) {
            workspace.terminal.beginRename(id: tab.id)
            workspace.terminal.commitRename(id: tab.id, name: name)
        }
    }

    @Test func aPillDroppedOnTheRightEdgeSplitsWithItsSession() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await launch(fixture)
        defer { workspace.close() }
        await openFiles(workspace)
        name(workspace, ["one", "two"])
        let tab = try #require(workspace.terminal.tabs.first)
        let session = try #require(tab.session)
        let view = tab.hostedView

        let item = TabStripDragState.Item.panelTerminal(tab.id)
        workspace.beginTabDrag(item)
        #expect(workspace.tabDrag.isDragging, "the edge zones show")
        #expect(workspace.canDropAtEditorEdge(item))
        await workspace.dropDraggedTab(item, atEdge: .secondary, payload: TabStripDragState.payload(of: item))?.value
        #expect(!workspace.tabDrag.isDragging)
        #expect(names(workspace, .primary) == ["README.md", "notes.txt"])
        #expect(names(workspace, .secondary) == ["one"])
        #expect(workspace.editorTabs.activeTab?.terminal === tab, "shown with the keyboard")
        #expect(tab.session === session && tab.hostedView === view)
        #expect(fixture.sessionProvider.sessions.allSatisfy { $0.startCount == 1 && $0.terminateCount == 0 })
    }

    @Test func aForeignOrLonePillEdgeDropMovesNothing() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await launch(fixture)
        defer { workspace.close() }
        let tab = try #require(workspace.terminal.tabs.first)
        let item = TabStripDragState.Item.panelTerminal(tab.id)
        #expect(!workspace.canDropAtEditorEdge(item), "an empty editor area: nothing to split from")
        await openFiles(workspace)
        #expect(workspace.dropDraggedTab(item, atEdge: .secondary, payload: "/etc/hosts") == nil)
        #expect(!tab.isInEditorArea && !workspace.editorTabs.isSplit)
    }

    @Test func aChipDroppedOnTheOtherPanesStripMovesThere() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await launch(fixture)
        defer { workspace.close() }
        await openFiles(workspace)
        name(workspace, ["one", "two"])
        let ids = workspace.terminal.tabs.map(\.id)
        await workspace.drop(.panelTerminal(ids[0]), atEdge: .secondary)?.value
        let readme = try #require(workspace.editorTabs.tab(for: Self.readme))
        await workspace.drop(.editorTab(readme.id), on: .secondaryEditor, atSlot: 0)?.value
        #expect(names(workspace, .secondary) == ["README.md", "one"])
        await workspace.drop(.panelTerminal(ids[1]), on: .secondaryEditor, atSlot: 1)?.value
        #expect(names(workspace, .secondary) == ["README.md", "two", "one"])
        #expect(names(workspace, .primary) == ["notes.txt"])
    }

    @Test func commandBackslashAndThePaneKeys() async {
        let fixture = WorkspaceFixture()
        let workspace = await launch(fixture)
        defer { workspace.close() }
        #expect(!workspace.canSplitActiveEditorTab && workspace.splitActiveEditorTab() == nil, "no tab")
        await openFiles(workspace)
        #expect(workspace.canSplitActiveEditorTab)
        await workspace.splitActiveEditorTab()?.value
        #expect(names(workspace, .secondary) == ["notes.txt"])
        #expect(workspace.focusEditorPane(.secondary) == nil, "it has the keyboard")
        await workspace.focusEditorPane(.primary)?.value
        #expect(workspace.editorTabs.activeTab?.url == Self.readme)
        await workspace.focusEditorPane(.secondary)?.value
        #expect(workspace.editorTabs.activeTab?.url == Self.notes)
    }

    @Test func aTerminalInTheUnfocusedPaneIsInViewForTheBell() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await launch(fixture)
        defer { workspace.close() }
        workspace.terminal.setWindowOnScreen(true)
        await openFiles(workspace)
        let tab = try #require(workspace.terminal.tabs.first)
        await workspace.drop(.panelTerminal(tab.id), atEdge: .secondary)?.value
        #expect(workspace.terminal.bellVisibility(of: tab.id) == .inView)
        await workspace.focusEditorPane(.primary)?.value
        #expect(workspace.terminal.editorAreaOtherPaneTabID == tab.id)
        #expect(workspace.terminal.bellVisibility(of: tab.id) == .inView, "shown in the other pane")
    }

    @Test func closingTheOnlyTerminalOfAPaneUnsplits() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await launch(fixture)
        defer { workspace.close() }
        await openFiles(workspace)
        let tab = try #require(workspace.terminal.tabs.first)
        await workspace.drop(.panelTerminal(tab.id), atEdge: .secondary)?.value
        #expect(workspace.editorTabs.isSplit)
        await workspace.terminal.requestCloseTab(id: tab.id).value
        #expect(await Poll.until { !workspace.editorTabs.isSplit })
        #expect(workspace.editorTabs.activeTab?.url == Self.notes)
    }

    @Test func showingTerminalsInThePanelUnsplitsATerminalOnlyPane() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await launch(fixture)
        defer { workspace.close() }
        await openFiles(workspace)
        await workspace.showTerminalsAsTabs().value
        let terminals = workspace.editorTabs.tabs.compactMap(\.terminal)
        let first = try #require(workspace.editorTabs.tab(forTerminal: terminals[0].id))
        await workspace.drop(.editorTab(first.id), atEdge: .secondary)?.value
        #expect(workspace.editorTabs.isSplit)
        await workspace.showTerminalsInPanel().value
        #expect(await Poll.until { !workspace.editorTabs.isSplit })
        let allFiles = workspace.editorTabs.tabs.allSatisfy(\.isFile)
        #expect(allFiles)
    }

    @Test func terminalsAndFilesComeBackInTheirPanes() async throws {
        let fixture = WorkspaceFixture()
        let first = await launch(fixture, tabs: 3)
        await openFiles(first)
        name(first, ["one", "two", "three"])
        let ids = first.terminal.tabs.map(\.id)
        await first.drop(.panelTerminal(ids[0]), atEdge: .secondary)?.value // Right: one.
        await first.drop(.panelTerminal(ids[2]), on: .editor, atSlot: 0)?.value // Left: three, README, notes.
        let notes = try #require(first.editorTabs.tab(for: Self.notes))
        await first.drop(.editorTab(notes.id), on: .secondaryEditor, atSlot: 1)?.value // Right: one, notes.
        first.editorTabs.setDividerFraction(0.4)
        #expect(names(first, .primary) == ["three", "README.md"])
        #expect(names(first, .secondary) == ["one", "notes.txt"])
        await first.terminal.captureFolders() // Quit: the panes are written.
        first.close()

        let second = await launch(fixture, tabs: 0)
        defer { second.close() }
        #expect(await Poll.until { second.editorTabs.tabs.count == 4 && second.editorTabs.isSplit })
        #expect(names(second, .primary) == ["three", "README.md"])
        #expect(names(second, .secondary) == ["one", "notes.txt"])
        #expect(second.editorTabs.panes.fraction == 0.4)
        #expect(second.terminal.panelTabs.map(\.customName) == ["two"])
    }
}
