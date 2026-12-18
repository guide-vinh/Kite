import CoreKit
import Foundation
@testable import Kite
import Testing

/// REOPENTAB in the workspace: terminal tabs (panel and editor area) come back as fresh shells in their folder with
/// their name and, while Restore terminal output is on, their output; never a command; editor and terminal tabs share
/// one list per project, newest first.
@MainActor
struct WorkspaceReopenClosedTabTests {
    private static let project = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)
    private static let folder = project.appending(path: "src", directoryHint: .isDirectory)

    /// A started workspace with `count` terminal tabs, its panel remembering through `fixture.store`.
    private func workspace(_ fixture: WorkspaceFixture, tabs count: Int = 2) async -> WorkspaceViewModel {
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

    private func session(of tab: TerminalTab) throws -> FakeTerminalSession {
        try #require(tab.session as? FakeTerminalSession)
    }

    @Test func aPanelTerminalComesBackNamedInItsFolderWithoutACommand() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await workspace(fixture)
        defer { workspace.close() }
        let tab = workspace.terminal.tabs[0]
        workspace.terminal.beginRename(id: tab.id)
        workspace.terminal.commitRename(id: tab.id, name: "build")
        #expect(tab.customName == "build")
        try session(of: tab).shellWorkingDirectoryResult = Self.folder
        await workspace.terminal.requestCloseTab(id: tab.id).value
        #expect(workspace.closedTabs.canReopen)

        await workspace.reopenClosedTab().value
        let reopened = workspace.terminal.tabs[0]
        #expect(reopened.id != tab.id)
        #expect(reopened.customName == "build")
        #expect(!reopened.isInEditorArea)
        #expect(workspace.terminal.selectedTabID == reopened.id)
        #expect(workspace.toolWindows.isTerminalVisible)
        let configuration = try #require(try session(of: reopened).configuration)
        #expect(configuration.workingDirectory == Self.folder, "where the shell was, read before it ended")
        #expect(configuration.startupCommand == nil, "no command runs again")
        #expect(!workspace.closedTabs.canReopen)
    }

    @Test func outputComesBackWhileRestoreTerminalOutputIsOn() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await workspace(fixture)
        defer { workspace.close() }
        let tab = workspace.terminal.tabs[1]
        try session(of: tab).scrollbackTextResult = "old output"
        await workspace.terminal.requestCloseTab(id: tab.id).value
        #expect(try session(of: tab).scrollbackTextRequests.map(\.maxLines) == [Limits.maxRestoredScrollbackLines])

        await workspace.reopenClosedTab().value
        let configuration = try #require(try session(of: workspace.terminal.tabs[1]).configuration)
        #expect(configuration.restoredScrollback?.text == "old output")
    }

    @Test func noOutputIsKeptWhileRestoreTerminalOutputIsOff() async throws {
        let fixture = WorkspaceFixture()
        fixture.store.set(false, for: AppSettings.terminalRestoresScrollback)
        let workspace = await workspace(fixture)
        defer { workspace.close() }
        let tab = workspace.terminal.tabs[1]
        try session(of: tab).scrollbackTextResult = "old output"
        await workspace.terminal.requestCloseTab(id: tab.id).value
        #expect(try session(of: tab).scrollbackTextRequests.isEmpty)

        await workspace.reopenClosedTab().value
        let configuration = try #require(try session(of: workspace.terminal.tabs[1]).configuration)
        #expect(configuration.restoredScrollback == nil)
    }

    @Test func anEditorAreaTerminalComesBackToTheStripActive() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await workspace(fixture)
        defer { workspace.close() }
        let tab = workspace.terminal.tabs[0]
        await workspace.moveTerminalToEditorArea(tab.id)?.value
        let stripTab = try #require(workspace.editorTabs.tab(forTerminal: tab.id))
        #expect(await workspace.editorTabs.close(stripTab.id))
        #expect(await Poll.until { workspace.editorTabs.tabs.isEmpty })

        await workspace.reopenClosedTab().value
        #expect(await Poll.until { workspace.editorTabs.activeTab?.terminal != nil })
        let reopened = try #require(workspace.editorTabs.activeTab?.terminal)
        #expect(reopened.isInEditorArea)
        #expect(workspace.terminal.editorAreaActiveTabID == reopened.id)
        #expect(workspace.closedTabs.entries.isEmpty, "the strip's close is noted once, by the terminal")
    }

    @Test func filesAndTerminalsShareOneListNewestFirst() async {
        let fixture = WorkspaceFixture()
        let file = Self.project.appending(path: "a.swift")
        fixture.textFiles.setText("a\n", at: file, fingerprint: FakeTextFileService.fingerprint(1))
        let workspace = await workspace(fixture)
        defer { workspace.close() }
        await workspace.editorTabs.open(file, mode: .permanent)
        #expect(await workspace.editorTabs.closeActive())
        await workspace.terminal.requestCloseTab(id: workspace.terminal.tabs[1].id).value
        #expect(workspace.closedTabs.entries.count == 2)

        await workspace.reopenClosedTab().value
        #expect(workspace.terminal.tabs.count == 2, "the terminal first")
        #expect(workspace.editorTabs.tabs.isEmpty)
        await workspace.reopenClosedTab().value
        #expect(workspace.editorTabs.tabs.map(\.url) == [file])
    }

    @Test func eachProjectHasItsOwnList() async {
        let fixture = WorkspaceFixture()
        let first = await workspace(fixture)
        defer { first.close() }
        let second = fixture.makeWorkspace(project: URL(filePath: "/projects/beta", directoryHint: .isDirectory))
        defer { second.close() }
        await first.terminal.requestCloseTab(id: first.terminal.tabs[1].id).value
        #expect(first.closedTabs.canReopen)
        #expect(!second.closedTabs.canReopen)
        await second.reopenClosedTab().value
        #expect(first.closedTabs.canReopen, "Reopen in another project takes nothing from this one")
    }
}
