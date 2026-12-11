import CoreKit
import Foundation
@testable import Kite
import Testing

/// LIVE018 (a): a terminal restored into the editor area is shown there after a relaunch, not "No file open" beside its
/// chip: the editor area's active terminal comes back active, a restored terminal is shown when no tab is active, and
/// a remembered file that was active stays active. Two workspaces over one settings store stand for quit + relaunch.
@MainActor
struct WorkspaceTerminalTabsRestoreTests {
    private static let project = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)
    private static let readme = project.appending(path: "README.md")

    /// A workspace whose terminal remembers its tabs in `fixture.store` (every folder exists), its first tabs open.
    private func launch(_ fixture: WorkspaceFixture, tabs count: Int = 2) async -> WorkspaceViewModel {
        let loader = ShellEnvironmentLoader(provider: fixture.provider)
        let terminal = TerminalTabsViewModel(
            loader: loader, sessionProvider: fixture.sessionProvider,
            appearance: AppearanceSettingsViewModel(store: fixture.store, appearanceApplier: FakeAppearanceApplier()),
            projectRoot: Self.project, logger: WorkspaceFixture.logger, aiSession: .inert(settings: fixture.store),
            memory: TerminalTabsMemory(
                store: fixture.store,
                folderExists: { _ in true },
                folderReadTimeout: .seconds(1)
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

    @Test func aRestoredTopStripTerminalIsShownInTheEditorArea() async throws {
        let fixture = WorkspaceFixture()
        let first = await launch(fixture)
        let moved = try #require(first.terminal.tabs.first)
        first.terminal.beginRename(id: moved.id)
        first.terminal.commitRename(id: moved.id, name: "upper")
        await first.moveTerminalToEditorArea(moved.id)?.value
        first.close()

        let second = await launch(fixture, tabs: 0)
        defer { second.close() }
        #expect(await Poll.until { second.editorTabs.activeTab?.terminal != nil })
        let shown = try #require(second.editorTabs.activeTab?.terminal)
        #expect(shown.customName == "upper")
        #expect(shown.isInEditorArea)
        #expect(second.terminal.editorAreaActiveTabID == shown.id, "the editor area shows this terminal")
        #expect(second.terminal.panelTabs.count == 1)
    }

    @Test func aRestoredTerminalIsShownWhenNoTabWasActive() async {
        let fixture = WorkspaceFixture()
        let record = TerminalTabsRecord(
            project: Self.project,
            tabs: [TerminalTabRecord(customName: "upper", folder: nil, isInEditorArea: true)], // No active flag.
            selectedIndex: 0
        )
        fixture.store.set([record], for: AppSettings.terminalOpenTabs)
        let workspace = await launch(fixture, tabs: 0)
        defer { workspace.close() }
        #expect(await Poll.until { workspace.editorTabs.activeTab?.terminal?.customName == "upper" })
    }

    @Test func aRememberedActiveFileStaysActiveOverAnInactiveTerminal() async throws {
        let fixture = WorkspaceFixture()
        fixture.textFiles.setText("hello\n", at: Self.readme, fingerprint: FakeTextFileService.fingerprint(1))
        let first = await launch(fixture)
        let moved = try #require(first.terminal.tabs.first)
        await first.moveTerminalToEditorArea(moved.id)?.value
        await first.editorTabs.open(Self.readme, mode: .permanent) // The file is active at quit.
        #expect(first.terminal.editorAreaActiveTabID == nil)
        first.close()

        let second = await launch(fixture, tabs: 0)
        defer { second.close() }
        #expect(await Poll.until { second.editorTabs.tabs.contains { $0.terminal != nil } })
        #expect(await Poll.until { second.editorTabs.activeTab?.url == Self.readme })
        #expect(second.editorTabs.activeTab?.terminal == nil)
    }

    @Test func theActiveTerminalWinsOverTheRememberedFile() async throws {
        let fixture = WorkspaceFixture()
        fixture.textFiles.setText("hello\n", at: Self.readme, fingerprint: FakeTextFileService.fingerprint(1))
        let first = await launch(fixture)
        await first.editorTabs.open(Self.readme, mode: .permanent)
        let moved = try #require(first.terminal.tabs.first)
        await first.moveTerminalToEditorArea(moved.id)?.value // The terminal is active at quit.
        first.close()

        let second = await launch(fixture, tabs: 0)
        defer { second.close() }
        #expect(await Poll.until { second.editorTabs.activeTab?.terminal != nil })
        #expect(second.editorTabs.tabs.contains { $0.url == Self.readme }, "the file tab is restored too")
    }

    /// PANERESTORE (run 48717331244 h11): Tabs layout split into two panes, the terminals on the left, the file on the
    /// right with the keyboard at quit. After the relaunch the file is the active tab again, its pane has the keyboard,
    /// and the left pane shows a terminal without taking it.
    @Test func theRightPanesFileKeepsTheKeyboardOverTheTerminalsInTabsLayout() async throws {
        let fixture = WorkspaceFixture()
        fixture.textFiles.setText("hello\n", at: Self.readme, fingerprint: FakeTextFileService.fingerprint(1))
        let first = await launch(fixture)
        await first.terminal.pendingNewTab?.value
        await first.showTerminalsAsTabs().value
        await first.editorTabs.open(Self.readme, mode: .permanent)
        let file = try #require(first.editorTabs.activeTab)
        #expect(await first.editorTabs.moveToOtherPane(file.id))
        #expect(first.editorTabs.panes.focusedPane == .secondary)
        #expect(first.terminal.editorAreaActiveTabID == nil, "the file has the keyboard at quit")
        first.close()

        let second = await launch(fixture, tabs: 0)
        defer { second.close() }
        #expect(await Poll.until { second.editorTabs.terminalOrder.count == 2 && second.editorTabs.isSplit })
        let lost = await Poll.until(timeout: .seconds(1)) { second.editorTabs.activeTab?.url != Self.readme }
        #expect(!lost, "a terminal took the active tab (and the keyboard's pane) from the file")
        #expect(second.editorTabs.panes.focusedPane == .secondary)
        #expect(second.editorTabs.activeTab(in: .primary)?.terminal != nil, "the left pane shows a terminal")
        #expect(!second.editorTabs.mayTakeFocusOnShow(in: .primary), "without taking the keyboard as it is shown")
        #expect(second.editorTabs.mayTakeFocusOnShow(in: .secondary))
    }

    /// PANERESTORE p2 (run 48727974869): the left pane shows the second of two terminals while the right pane's file
    /// has the keyboard. After the relaunch the left pane shows that terminal again, not the strip's first one.
    @Test func theOtherPaneShowsItsTerminalAgainAfterARelaunch() async throws {
        let fixture = WorkspaceFixture()
        fixture.textFiles.setText("hello\n", at: Self.readme, fingerprint: FakeTextFileService.fingerprint(1))
        let first = await launch(fixture)
        await first.terminal.pendingNewTab?.value
        for (tab, name) in zip(first.terminal.tabs, ["one", "two"]) {
            first.terminal.beginRename(id: tab.id)
            first.terminal.commitRename(id: tab.id, name: name)
        }
        await first.showTerminalsAsTabs().value
        await first.editorTabs.open(Self.readme, mode: .permanent)
        let file = try #require(first.editorTabs.activeTab)
        #expect(await first.editorTabs.moveToOtherPane(file.id))
        let two = try #require(first.terminal.tabs.last)
        await first.editorTabs.activate(try #require(first.editorTabs.tab(forTerminal: two.id)).id)
        await first.editorTabs.focus(.secondary)
        #expect(first.editorTabs.activeTab?.url == Self.readme, "the file has the keyboard at quit")
        #expect(first.editorTabs.activeTab(in: .primary)?.terminal?.customName == "two")
        #expect(first.editorTabs.tabs(in: .primary).first?.terminal?.customName == "one", "not the pane's first tab")
        first.close()

        let second = await launch(fixture, tabs: 0)
        defer { second.close() }
        #expect(await Poll.until { second.editorTabs.terminalOrder.count == 2 && second.editorTabs.isSplit })
        #expect(second.editorTabs.activeTab?.url == Self.readme)
        #expect(second.editorTabs.activeTab(in: .primary)?.terminal?.customName == "two")
        #expect(second.terminal.editorAreaOtherPaneTabID == second.editorTabs.activeTab(in: .primary)?.terminal?.id)
    }
}
