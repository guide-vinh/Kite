import CoreKit
import Foundation
@testable import Kite
import Testing

/// CROSSMODE F1, F2, F14 (report 2026-12-05-crossmode): what starts a tab in Tabs layout acts on the tab it opened,
/// never on the panel's selection (which Tabs layout does not move): a Run task's tab is named and tracked, a New AI
/// Session's tab is tagged with its session name (so the next one gets another name); and the startup's first tab
/// does not drop the remembered file tabs.
@MainActor
struct WorkspaceTabsLayoutStartTests {
    private static let project = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)

    /// A workspace whose terminal remembers its tabs and mode in `fixture.store`, its first tabs open.
    private func launch(_ fixture: WorkspaceFixture, tabs count: Int = 1) async -> WorkspaceViewModel {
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
        await workspace.terminal.pendingNewTab?.value
        return workspace
    }

    @Test func aRunTaskInTabsLayoutNamesAndTracksItsTab() async throws {
        let run = await RunPanelFixture()
        defer { run.workspace.close() }
        await run.workspace.showTerminalsAsTabs().value
        await run.detect()

        run.run.run(RunPanelFixture.build)
        let opened = try #require(run.workspace.terminal.tabs.last)
        #expect(opened.isInEditorArea)
        #expect(opened.displayTitle == "build", "the tab is named after the task")
        #expect(run.run.latestRun?.tabID == opened.id, "the run follows the new tab")
        #expect(run.run.latestRun?.task == RunPanelFixture.build)
        #expect(await Poll.until { run.workspace.editorTabs.activeTab?.terminal?.id == opened.id })
    }

    @Test func twoAISessionsInTabsLayoutAreTaggedWithDistinctNames() async {
        let fixture = WorkspaceFixture()
        let workspace = await launch(fixture)
        defer { workspace.close() }
        await workspace.showTerminalsAsTabs().value

        await workspace.terminal.startAISession(agent: .claudeCode)
        await workspace.terminal.startAISession(agent: .claudeCode)
        let started = Array(workspace.terminal.tabs.suffix(2))
        let lines = fixture.sessionProvider.configurations.suffix(2).map(\.startupCommand)
        #expect(lines == ["claude --name alpha", "claude --name alpha-2"], "the second session gets its own name")
        #expect(started.map(\.claudeSessionName) == ["alpha", "alpha-2"], "each new tab is tagged")
        #expect(workspace.terminal.tabs.first?.claudeSessionName == nil, "the first, plain tab is not tagged")
        let allInEditorArea = started.allSatisfy(\.isInEditorArea)
        #expect(allInEditorArea)
    }

    @Test func theCoordinatorInTabsLayoutTagsItsOwnTab() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await launch(fixture)
        defer { workspace.close() }
        await workspace.showTerminalsAsTabs().value
        let plain = try #require(workspace.terminal.tabs.first)

        await workspace.terminal.startCoordinatorSession(line: "claude --name \(CoordinatorHub.sessionName)")
        let coordinator = try #require(workspace.terminal.coordinatorTab)
        #expect(coordinator.id != plain.id, "the new tab, not the one that was there")
        #expect(plain.claudeSessionName == nil)
    }

    /// F14: in Tabs layout with no terminal tab remembered, the startup's first tab opens in the strip; the editor's
    /// own restore must still bring the remembered file tabs back (it skipped them once the strip had a tab).
    @Test func theFirstTerminalTabDoesNotDropTheRememberedFiles() async throws {
        let fixture = WorkspaceFixture()
        let readme = Self.project.appending(path: "README.md")
        fixture.textFiles.setText("hello\n", at: readme, fingerprint: FakeTextFileService.fingerprint(1))
        let first = await launch(fixture)
        await first.showTerminalsAsTabs().value
        await first.editorTabs.open(readme, mode: .permanent)
        for tab in first.terminal.tabs {
            first.terminal.closeTab(id: tab.id)
        }
        #expect(await Poll.until { first.editorTabs.terminalOrder.isEmpty })
        first.close()

        let second = await launch(fixture, tabs: 0)
        defer { second.close() }
        #expect(await Poll.until { second.editorTabs.terminalOrder.count == 1 }, "the first tab is in the strip")
        await second.editorTabs.restore() // The workspace's start, after the first tab.
        #expect(second.editorTabs.tabs.contains { $0.url == readme }, "the remembered file is back")
        let stored = fixture.store.value(for: AppSettings.editorOpenTabs)
        let record = try #require(EditorTabsRecord.record(for: Self.project, in: stored))
        #expect(record.tabs.map(\.url) == [readme], "and still remembered")
    }
}
