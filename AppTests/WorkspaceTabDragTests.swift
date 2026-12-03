import CoreKit
import Foundation
@testable import Kite
import Testing

/// DRAGTABS in the workspace: a pill dropped into the editor strip lands at the slot, a terminal chip dropped into the
/// panel lands at the slot there, both by ⌃⌘T's path (same tab, session and view; one start, no terminate); file tabs
/// reorder in the strip and never go into the panel; a foreign payload moves nothing; the editor strip's terminals and
/// their places among the files come back after a relaunch.
@MainActor
struct WorkspaceTabDragTests {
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

    /// The strip as names: a file's name, or a terminal's title.
    private func strip(_ workspace: WorkspaceViewModel) -> [String] {
        workspace.editorTabs.tabs.map { $0.terminal?.displayTitle ?? $0.url.lastPathComponent }
    }

    private func openFiles(_ workspace: WorkspaceViewModel) async {
        await workspace.editorTabs.open(Self.readme, mode: .permanent)
        await workspace.editorTabs.open(Self.notes, mode: .permanent)
    }

    @Test func aPillDroppedBetweenTwoFilesLandsThereWithItsSession() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await launch(fixture)
        defer { workspace.close() }
        await openFiles(workspace)
        let tab = try #require(workspace.terminal.tabs.first)
        let session = try #require(tab.session)
        let view = tab.hostedView

        let item = TabStripDragState.Item.panelTerminal(tab.id)
        workspace.beginTabDrag(item)
        await workspace.dropDraggedTab(
            item, on: .editor, atSlot: 1, payload: TabStripDragState.payload(of: item)
        )?.value
        #expect(strip(workspace) == ["README.md", tab.displayTitle, "notes.txt"])
        #expect(workspace.editorTabs.activeTab?.terminal === tab, "shown with the keyboard, as ⌃⌘T does")
        #expect(tab.isInEditorArea)
        #expect(tab.session === session)
        #expect(tab.hostedView === view)
        #expect(fixture.sessionProvider.sessions.allSatisfy { $0.startCount == 1 && $0.terminateCount == 0 })
    }

    @Test func aChipDroppedIntoThePanelLandsAtTheSlot() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await launch(fixture, tabs: 3)
        defer { workspace.close() }
        let ids = workspace.terminal.tabs.map(\.id)
        await workspace.moveTerminalToEditorArea(ids[2])?.value
        let chip = try #require(workspace.editorTabs.tab(forTerminal: ids[2]))
        let session = try #require(workspace.terminal.tabs[2].session)

        workspace.beginTabDrag(.editorTab(chip.id))
        #expect(workspace.tabDrag.accepts(.panel))
        await workspace.dropDraggedTab(
            .editorTab(chip.id), on: .panel, atSlot: 0, payload: TabStripDragState.payload(of: .editorTab(chip.id))
        )?.value
        #expect(workspace.terminal.panelTabs.map(\.id) == [ids[2], ids[0], ids[1]])
        #expect(workspace.terminal.selectedTabID == ids[2])
        #expect(workspace.editorTabs.tabs.isEmpty)
        #expect(workspace.terminal.tabs.first { $0.id == ids[2] }?.session === session)
        #expect(fixture.sessionProvider.sessions.allSatisfy { $0.startCount == 1 && $0.terminateCount == 0 })
    }

    @Test func fileTabsReorderInTheStripButNeverEnterThePanel() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await launch(fixture)
        defer { workspace.close() }
        await openFiles(workspace)
        let readme = try #require(workspace.editorTabs.tab(for: Self.readme))

        workspace.beginTabDrag(.editorTab(readme.id))
        #expect(!workspace.tabDrag.accepts(.panel))
        #expect(workspace.drop(.editorTab(readme.id), on: .panel, atSlot: 0) == nil)
        #expect(workspace.terminal.panelTabs.count == 2)
        #expect(strip(workspace) == ["README.md", "notes.txt"])

        workspace.beginTabDrag(.editorTab(readme.id))
        workspace.dropDraggedTab(
            .editorTab(readme.id), on: .editor, atSlot: 2, payload: TabStripDragState.payload(of: .editorTab(readme.id))
        )
        #expect(strip(workspace) == ["notes.txt", "README.md"])
        let stored = fixture.store.value(for: AppSettings.editorOpenTabs)
        let record = EditorTabsRecord.record(for: Self.project, in: stored)
        #expect(record?.tabs.map(\.url) == [Self.notes, Self.readme], "the files' order is written")
    }

    @Test func aForeignPayloadMovesNothing() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await launch(fixture)
        defer { workspace.close() }
        let ids = workspace.terminal.tabs.map(\.id)
        workspace.beginTabDrag(.panelTerminal(ids[0]))
        #expect(workspace.dropDraggedTab(.panelTerminal(ids[0]), on: .editor, atSlot: 0, payload: "/etc/hosts") == nil)
        #expect(workspace.editorTabs.tabs.isEmpty)
        #expect(!workspace.tabDrag.accepts(.editor), "the drop ended the drag")
        workspace.beginTabDrag(.panelTerminal(ids[0]))
        let item = TabStripDragState.Item.panelTerminal(ids[0])
        workspace.dropDraggedTab(item, on: .panel, atSlot: 2, payload: TabStripDragState.payload(of: item))
        #expect(workspace.terminal.panelTabs.map(\.id) == [ids[1], ids[0]])
    }

    @Test func terminalsComeBackBetweenTheSameFilesAndInOrder() async throws {
        let fixture = WorkspaceFixture()
        let first = await launch(fixture, tabs: 3)
        await openFiles(first)
        let ids = first.terminal.tabs.map(\.id)
        for (id, name) in zip(ids, ["one", "two", "three"]) {
            first.terminal.beginRename(id: id)
            first.terminal.commitRename(id: id, name: name)
        }
        await first.drop(.panelTerminal(ids[0]), on: .editor, atSlot: 0)?.value // one, README, notes
        await first.drop(.panelTerminal(ids[2]), on: .editor, atSlot: 2)?.value // one, README, three, notes
        let chip = try #require(first.editorTabs.tab(forTerminal: ids[0]))
        first.drop(.editorTab(chip.id), on: .editor, atSlot: 3) // README, three, one, notes
        first.drop(.panelTerminal(ids[1]), on: .panel, atSlot: 0) // The panel's only tab: nothing.
        #expect(strip(first) == ["README.md", "three", "one", "notes.txt"])
        await first.terminal.captureFolders() // Quit: the strip's places are written.
        first.close()

        let second = await launch(fixture, tabs: 0)
        defer { second.close() }
        #expect(await Poll.until { second.editorTabs.tabs.count == 4 })
        #expect(strip(second) == ["README.md", "three", "one", "notes.txt"])
        #expect(second.terminal.editorAreaTabs.map(\.customName) == ["three", "one"])
        #expect(second.terminal.panelTabs.map(\.customName) == ["two"])
    }
}
