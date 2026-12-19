import CoreKit
import Foundation
@testable import Kite
import Testing

/// ADR 2026-12-04 terminal-layout-mode: the project's terminals in the panel (split) or as editor tabs. The switch
/// moves
/// every terminal in order and keeps the shown one shown; new tabs (⌘T, New AI Session, a Run task) open in the mode's
/// place; closing the last tab keeps the mode; the mode is per project and comes back after a relaunch with the
/// remembered tabs in the strip; a drag that empties the panel switches to tabs, one back into the panel to split.
@MainActor
struct WorkspaceTerminalLayoutModeTests {
    private static let project = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)
    private static let other = URL(filePath: "/projects/beta", directoryHint: .isDirectory)

    /// A workspace whose terminal remembers its tabs and mode in `fixture.store`, its first tabs open.
    private func launch(
        _ fixture: WorkspaceFixture, project: URL = Self.project, tabs count: Int = 3
    ) async -> WorkspaceViewModel {
        let loader = ShellEnvironmentLoader(provider: fixture.provider)
        let terminal = TerminalTabsViewModel(
            loader: loader, sessionProvider: fixture.sessionProvider,
            appearance: AppearanceSettingsViewModel(store: fixture.store, appearanceApplier: FakeAppearanceApplier()),
            projectRoot: project, logger: WorkspaceFixture.logger, aiSession: .inert(settings: fixture.store),
            memory: TerminalTabsMemory(
                store: fixture.store,
                folderExists: { _ in true },
                folderReadTimeout: .seconds(1)
            )
        )
        let workspace = fixture.makeWorkspace(project: project, loader: loader, terminal: terminal)
        await workspace.environmentLoader.load()
        await workspace.terminal.activate()
        while workspace.terminal.tabs.count < count {
            workspace.terminal.newTab()
        }
        await workspace.terminal.pendingNewTab?.value
        return workspace
    }

    @Test func showingAsTabsMovesEveryTerminalInOrderAndKeepsTheShownOne() async {
        let fixture = WorkspaceFixture()
        let workspace = await launch(fixture)
        defer { workspace.close() }
        let ids = workspace.terminal.tabs.map(\.id)
        workspace.terminal.select(id: ids[1])
        let sessions = workspace.terminal.tabs.map(\.session)

        await workspace.toggleTerminalLayoutMode().value
        #expect(workspace.terminal.layoutMode == .tabs)
        #expect(workspace.terminal.panelTabs.isEmpty)
        #expect(workspace.editorTabs.terminalOrder == ids, "the panel's order")
        #expect(workspace.editorTabs.activeTab?.terminal?.id == ids[1], "the selected one stays shown")
        #expect(workspace.terminal.editorAreaActiveTabID == ids[1])
        #expect(workspace.terminal.focusClaimTabID == ids[1], "and takes the keyboard")
        let kept = zip(workspace.terminal.tabs.map(\.session), sessions).allSatisfy { now, before in now === before }
        #expect(kept, "same sessions")
        #expect(fixture.store.value(for: AppSettings.terminalTabsLayoutProjects).contains(Self.project))
    }

    @Test func showingInPanelMovesThemBackInStripOrderWithTheActiveSelected() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await launch(fixture)
        defer { workspace.close() }
        let ids = workspace.terminal.tabs.map(\.id)
        await workspace.showTerminalsAsTabs().value
        let active = try #require(workspace.editorTabs.tab(forTerminal: ids[2]))
        await workspace.editorTabs.selectFromStrip(active.id)

        await workspace.toggleTerminalLayoutMode().value
        #expect(workspace.terminal.layoutMode == .split)
        #expect(workspace.terminal.panelTabs.map(\.id) == ids)
        #expect(workspace.editorTabs.tabs.isEmpty)
        #expect(workspace.terminal.selectedTabID == ids[2])
        #expect(workspace.toolWindows.isTerminalVisible)
        #expect(!fixture.store.value(for: AppSettings.terminalTabsLayoutProjects).contains(Self.project))
    }

    @Test func newTabsOpenInTheModesPlaceAndClosingTheLastKeepsTabs() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await launch(fixture, tabs: 1)
        defer { workspace.close() }
        workspace.toolWindows.hide(.terminal)
        await workspace.showTerminalsAsTabs().value

        workspace.terminal.newTab() // ⌘T
        await workspace.terminal.pendingNewTab?.value
        #expect(await Poll.until { workspace.editorTabs.terminalOrder.count == 2 })
        #expect(workspace.terminal.panelTabs.isEmpty)
        #expect(!workspace.toolWindows.isTerminalVisible, "⌘T leaves the hidden panel hidden")
        let opened = try #require(workspace.terminal.tabs.last)
        #expect(await Poll.until { workspace.editorTabs.activeTab?.terminal?.id == opened.id }, "shown, active")

        for tab in workspace.terminal.tabs {
            workspace.terminal.closeTab(id: tab.id)
        }
        #expect(await Poll.until { workspace.editorTabs.tabs.isEmpty })
        #expect(workspace.terminal.layoutMode == .tabs, "closing the last one keeps tabs")
        #expect(workspace.terminal
            .openTab(workingDirectory: nil, startupCommand: "claude") != nil) // New AI Session, Run.
        #expect(workspace.terminal.panelTabs.isEmpty)
        #expect(await Poll.until { workspace.editorTabs.terminalOrder.count == 1 })
    }

    @Test func theTerminalKeyShowsTheTabInsteadOfThePanel() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await launch(fixture, tabs: 2)
        defer { workspace.close() }
        await workspace.showTerminalsAsTabs().value
        let shown = try #require(workspace.terminal.editorAreaActiveTabID)
        let readme = Self.project.appending(path: "README.md")
        fixture.textFiles.setText("hello\n", at: readme, fingerprint: FakeTextFileService.fingerprint(1))
        await workspace.editorTabs.open(readme, mode: .permanent)
        #expect(workspace.editorTabs.activeTab?.url == readme)

        workspace.toggleToolWindow(.terminal)
        #expect(await Poll.until { workspace.editorTabs.activeTab?.terminal?.id == shown })
        #expect(workspace.terminal.layoutMode == .tabs)
    }

    @Test func theModeAndThePlacesComeBackAfterARelaunch() async {
        let fixture = WorkspaceFixture()
        let first = await launch(fixture)
        let ids = first.terminal.tabs.map(\.id)
        first.terminal.select(id: ids[1])
        await first.showTerminalsAsTabs().value
        let names = first.terminal.tabs.map(\.displayTitle)
        first.close()

        let second = await launch(fixture, tabs: 0)
        defer { second.close() }
        #expect(second.terminal.layoutMode == .tabs)
        #expect(await Poll.until { second.editorTabs.terminalOrder.count == ids.count })
        #expect(second.terminal.panelTabs.isEmpty)
        #expect(second.terminal.tabs.map(\.displayTitle) == names)
        #expect(await Poll.until { second.editorTabs.activeTab?.terminal != nil }, "a terminal is shown, no empty area")
    }

    @Test func aRememberedPanelTabComesBackAsATabInTabsMode() async {
        let fixture = WorkspaceFixture()
        let first = await launch(fixture, tabs: 2)
        first.close()
        fixture.store.set([Self.project], for: AppSettings.terminalTabsLayoutProjects)

        let second = await launch(fixture, tabs: 0)
        defer { second.close() }
        #expect(await Poll.until { second.editorTabs.terminalOrder.count == 2 })
        #expect(second.terminal.panelTabs.isEmpty)
        #expect(await Poll.until { second.editorTabs.activeTab?.terminal != nil })
    }

    @Test func eachProjectKeepsItsOwnMode() async {
        let fixture = WorkspaceFixture()
        let alpha = await launch(fixture, tabs: 1)
        let beta = await launch(fixture, project: Self.other, tabs: 1)
        defer {
            alpha.close()
            beta.close()
        }
        await alpha.showTerminalsAsTabs().value
        #expect(alpha.terminal.layoutMode == .tabs)
        #expect(beta.terminal.layoutMode == .split)
        #expect(beta.terminal.panelTabs.count == 1)
        #expect(fixture.store.value(for: AppSettings.terminalTabsLayoutProjects) == [Self.project])
    }

    /// DRAGTABS: one drag moves one terminal and keeps the mode (the panel stays a drop target to drag it back); the
    /// switch then moves every terminal, the dragged one included.
    @Test func aDragMovesOneTerminalAndTheSwitchStillMovesAll() async {
        let fixture = WorkspaceFixture()
        let workspace = await launch(fixture, tabs: 2)
        defer { workspace.close() }
        let ids = workspace.terminal.tabs.map(\.id)
        await workspace.moveTerminalToEditorArea(ids[0], atSlot: 0)?.value
        await workspace.moveTerminalToEditorArea(ids[1])?.value
        #expect(workspace.terminal.layoutMode == .split, "a drag never switches the mode")
        await workspace.moveTerminalToPanel(ids[0], atSlot: 0)?.value
        #expect(workspace.terminal.panelTabs.map(\.id) == [ids[0]], "dragged back: a mixed state")

        await workspace.toggleTerminalLayoutMode().value
        #expect(workspace.terminal.layoutMode == .tabs)
        #expect(workspace.terminal.panelTabs.isEmpty)
        #expect(workspace.editorTabs.terminalOrder == [ids[1], ids[0]], "the strip's then the panel's")
    }

    @Test func theSwitchReadsByTheModeInBothLanguages() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(TerminalLayoutHelpText.title(to: .tabs, bundle: english) == "Show Terminals as Tabs")
        #expect(TerminalLayoutHelpText.title(to: .split, bundle: english) == "Show Terminals in Panel")
        #expect(TerminalLayoutHelpText.title(to: .tabs, bundle: vietnamese) == "Hiện terminal dạng tab")
        #expect(TerminalLayoutHelpText.title(to: .split, bundle: vietnamese) == "Hiện terminal trong khung dưới")
        let locale = Locale(identifier: "en")
        for preset in KeymapPreset.allCases {
            let keymap = ShortcutRegistry.keymap(for: preset)
            let help = TerminalLayoutHelpText.help(to: .tabs, keymap: keymap, bundle: english, locale: locale)
            #expect(help == "Show Terminals as Tabs (⌃⌘T)", "\(preset)")
            let back = TerminalLayoutHelpText.help(to: .split, keymap: keymap, bundle: english, locale: locale)
            #expect(back == "Show Terminals in Panel (⌃⌘T)", "\(preset)")
        }
    }
}
