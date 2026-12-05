import CoreKit
import Foundation
@testable import Kite
import Testing

/// MAXRESTORE (PO: a maximized terminal tab came back un-maximized after the update relaunch): a project closed with
/// the editor area maximized for its terminal tab (Tabs mode) opens maximized again once its terminals are back in the
/// strip; without them (Restore terminal tabs off) it opens in the stored layout and forgets the maximize.
@MainActor
struct WorkspaceEditorMaximizeRestoreTests {
    private static let project = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)

    /// A workspace whose terminal remembers its tabs and mode in `fixture.store`, its first tabs open.
    private func launch(_ fixture: WorkspaceFixture, tabs count: Int) async -> WorkspaceViewModel {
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
        await workspace.terminal.pendingNewTab?.value
        return workspace
    }

    /// A first run in Tabs mode with `count` terminals, the editor area maximized, then closed.
    private func closeMaximized(_ fixture: WorkspaceFixture, tabs count: Int) async -> [UUID] {
        let first = await launch(fixture, tabs: count)
        await first.showTerminalsAsTabs().value
        first.toggleEditorMaximized()
        _ = await Poll.until { first.toolWindows.isEditorMaximized }
        let ids = first.terminal.tabs.map(\.id)
        first.close()
        return ids
    }

    @Test func aMaximizedTerminalTabComesBackMaximized() async {
        let fixture = WorkspaceFixture()
        let ids = await closeMaximized(fixture, tabs: 2)
        #expect(fixture.store.value(for: AppSettings.editorMaximizedProjects) == [Self.project])

        let second = await launch(fixture, tabs: 0)
        defer { second.close() }
        #expect(await Poll.until { second.editorTabs.terminalOrder.count == ids.count })
        #expect(await Poll.until { second.toolWindows.isEditorMaximized }, "maximized again")
        #expect(second.editorTabs.activeTab?.terminal != nil, "over its terminal tab")
        #expect(!second.toolWindows.isTerminalVisible && !second.toolWindows.isSidebarVisible)

        second.toggleEditorMaximized()
        #expect(await Poll.until { !second.toolWindows.isMaximized })
        #expect(fixture.store.value(for: AppSettings.editorMaximizedProjects).isEmpty)
    }

    @Test func withoutRestoredTerminalsItOpensInTheStoredLayout() async {
        let fixture = WorkspaceFixture()
        _ = await closeMaximized(fixture, tabs: 1)
        fixture.store.set(false, for: AppSettings.restoresTerminalTabs)

        let second = await launch(fixture, tabs: 0)
        defer { second.close() }
        #expect(await Poll.until { second.terminal.hasSettledFirstTabs })
        #expect(await Poll.until { fixture.store.value(for: AppSettings.editorMaximizedProjects).isEmpty })
        #expect(!second.toolWindows.isMaximized, "a fresh terminal is not maximized")
    }
}
