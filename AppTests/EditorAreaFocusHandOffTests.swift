import CoreKit
import Foundation
@testable import Kite
import Testing

/// FOCUSRACE (FLAKES0118 A2, gate 48827541441): an explicit request for an editor-area terminal (a strip click, Show
/// Next Tab, the acting terminal) is the one owner of the keyboard from then on. Two earlier intents raced it in the
/// hosted test's set-up (Tabs layout, a file opened, then another terminal selected):
/// - the move's claim (`TerminalTabsViewModel.focusClaimTabID`) that only a focus report of the moved terminal ends; a
///   report that never comes (its focus gained and lost before the KVO report ran) kept every other terminal from
///   taking the keyboard as it is shown;
/// - a file tab's focus request still pending (its editor not on screen yet), which takes the keyboard from the
///   terminal when that editor reaches a window later.
/// No window here, so no focus report ever comes: the bad interleaving is forced, not raced.
@MainActor
struct EditorAreaFocusHandOffTests {
    private static let project = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)
    private static let readme = project.appending(path: "README.md")

    /// Three terminals shown as tabs (the move's claim on the shown one, never reported focused) and README.md open.
    private func launch(_ fixture: WorkspaceFixture) async -> WorkspaceViewModel {
        fixture.textFiles.setText("hello\n", at: Self.readme, fingerprint: FakeTextFileService.fingerprint(1))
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
        while workspace.terminal.tabs.count < 3 {
            workspace.terminal.newTab()
        }
        await workspace.terminal.pendingNewTab?.value
        await workspace.showTerminalsAsTabs().value
        await workspace.editorTabs.open(Self.readme, mode: .permanent)
        return workspace
    }

    @Test func aSelectedTerminalMayTakeTheKeyboardThoughTheMovedOneNeverReportedFocus() async throws {
        let workspace = await launch(WorkspaceFixture())
        defer { workspace.close() }
        let claimed = try #require(workspace.terminal.focusClaimTabID, "the move left its claim")
        let other = try #require(workspace.terminal.tabs.first { $0.id != claimed })
        let strip = try #require(workspace.editorTabs.tab(forTerminal: other.id))

        await workspace.editorTabs.selectFromStrip(strip.id)

        #expect(workspace.editorTabs.activeTab?.terminal?.id == other.id)
        #expect(workspace.terminal.mayTakeFocus(tabID: other.id), "the selected terminal takes the keyboard as shown")
        #expect(!workspace.terminal.mayTakeFocus(tabID: claimed), "and the earlier claim's terminal does not")
    }

    @Test func aFileTabsPendingFocusRequestEndsWhenATerminalIsSelected() async throws {
        let workspace = await launch(WorkspaceFixture())
        defer { workspace.close() }
        let fileStrip = try #require(workspace.editorTabs.activeTab)
        await workspace.editorTabs.selectFromStrip(fileStrip.id) // A click on the file's tab: its editor is not shown.
        let buffer = try #require(workspace.editorTabs.activeEditor?.document?.buffer)
        try #require(buffer.isFocusRequested, "the file's request waits for its editor")
        let terminal = try #require(workspace.terminal.tabs.last)
        let terminalStrip = try #require(workspace.editorTabs.tab(forTerminal: terminal.id))

        await workspace.editorTabs.selectFromStrip(terminalStrip.id)

        #expect(workspace.editorTabs.activeTab?.terminal?.id == terminal.id)
        #expect(!buffer.isFocusRequested, "the file's editor must not take the keyboard when it reaches a window later")
    }

    @Test func aRequestForTheTerminalThatHasTheKeyboardLeavesNoClaimBehind() async throws {
        let workspace = await launch(WorkspaceFixture())
        defer { workspace.close() }
        let terminal = try #require(workspace.terminal.tabs.last)
        let strip = try #require(workspace.editorTabs.tab(forTerminal: terminal.id))
        await workspace.editorTabs.selectFromStrip(strip.id)
        workspace.terminal.updateFocus(tabID: terminal.id, isFocused: true) // Its view took the keyboard.

        await workspace.editorTabs.selectFromStrip(strip.id) // A click on its tab again: no focus change to report.

        #expect(workspace.terminal.focusClaimTabID == nil, "a claim its terminal never reports would linger")
        workspace.terminal.closeTab(id: terminal.id)
        for neighbour in workspace.terminal.tabs {
            #expect(workspace.terminal.mayTakeFocus(tabID: neighbour.id), "the terminal shown next takes the keyboard")
        }
    }
}
