import CoreKit
import Foundation
@testable import Kite
import Testing

/// SPLITKEY (ADR 2026-12-14-split-keyboard-after-relaunch): in Split layout the view that had the keyboard at quit has
/// it after the relaunch. An editor tab had it: the restored panel terminal does not take it on its own as it is shown,
/// and the workspace is told to give it to the editor. The panel terminal had it, or the record does not say (an older
/// build): the panel terminal takes it as before. Tabs layout keeps PANERESTORE's rules. Every record says which.
@MainActor
struct TerminalLaunchKeyboardTests {
    private let fixture = TerminalTestFixture()

    private var stored: TerminalTabsRecord? {
        TerminalTabsRecord.record(
            for: fixture.projectRoot, in: fixture.settings.value(for: AppSettings.terminalOpenTabs)
        )
    }

    /// Two panel tabs, the second selected, written by the last session with `editorHadKeyboard`.
    private func remember(editorHadKeyboard: Bool?) {
        let record = TerminalTabsRecord(
            project: fixture.projectRoot,
            tabs: [
                TerminalTabRecord(customName: "server", folder: nil),
                TerminalTabRecord(customName: "logs", folder: nil),
            ],
            selectedIndex: 1,
            editorHadKeyboard: editorHadKeyboard
        )
        fixture.settings.set([record], for: AppSettings.terminalOpenTabs)
    }

    private func openPanel(onEditorKeepsKeyboard: (@MainActor () -> Void)? = nil) async -> TerminalTabsViewModel {
        await fixture.loader.load()
        let viewModel = fixture.makeViewModel(memory: fixture.memory())
        viewModel.launchKeyboard.onEditorKeepsKeyboard = onEditorKeepsKeyboard
        await viewModel.activate()
        return viewModel
    }

    @Test func anEditorTabThatHadTheKeyboardKeepsItOverThePanelTerminal() async throws {
        remember(editorHadKeyboard: true)
        var told = 0
        let viewModel = await openPanel { told += 1 }
        let selected = try #require(viewModel.selectedTab)
        #expect(selected.customName == "logs")
        #expect(!viewModel.mayTakeFocus(tabID: selected.id), "the restored panel terminal does not take the keyboard")
        #expect(told == 1, "the workspace gives it to the editor")
        let other = try #require(viewModel.tabs.first { $0.id != selected.id })
        #expect(viewModel.mayTakeFocus(tabID: other.id), "only the restored selection is held")
    }

    @Test func thePanelTerminalThatHadTheKeyboardTakesItAgain() async throws {
        remember(editorHadKeyboard: false)
        var told = 0
        let viewModel = await openPanel { told += 1 }
        let selected = try #require(viewModel.selectedTab)
        #expect(viewModel.mayTakeFocus(tabID: selected.id))
        #expect(told == 0)
    }

    @Test func aRecordWithoutTheKeyLetsThePanelTerminalTakeIt() async throws {
        remember(editorHadKeyboard: nil)
        let older = try JSONEncoder().encode(fixture.settings.value(for: AppSettings.terminalOpenTabs))
        #expect(!String(decoding: older, as: UTF8.self).contains("editorHadKeyboard"), "as an older build writes it")
        #expect(try JSONDecoder().decode([TerminalTabsRecord].self, from: older).first?.editorHadKeyboard == nil)
        var told = 0
        let viewModel = await openPanel { told += 1 }
        let selected = try #require(viewModel.selectedTab)
        #expect(viewModel.mayTakeFocus(tabID: selected.id))
        #expect(told == 0)
    }

    @Test func tabsLayoutKeepsItsOwnRule() async {
        fixture.settings.set([fixture.projectRoot], for: AppSettings.terminalTabsLayoutProjects)
        remember(editorHadKeyboard: true)
        var told = 0
        let viewModel = await openPanel { told += 1 }
        #expect(viewModel.showsTerminalsAsTabs)
        #expect(viewModel.launchKeyboard.heldTabID == nil)
        #expect(told == 0)
    }

    @Test func theRuleReadsOnlyARecordOfThisBuildsFormats() {
        let project = fixture.projectRoot
        let tabs = [TerminalTabRecord(customName: nil, folder: nil)]
        let current = TerminalTabsRecord(project: project, tabs: tabs, selectedIndex: 0, editorHadKeyboard: true)
        let later = TerminalTabsRecord(
            project: project, tabs: tabs, selectedIndex: 0, editorHadKeyboard: true,
            version: TerminalTabsRecord.currentVersion + 1
        )
        #expect(TerminalLaunchKeyboard.decide(record: current, layout: .split) == .editor)
        #expect(TerminalLaunchKeyboard.decide(record: current, layout: .tabs) == .panelTerminal)
        #expect(TerminalLaunchKeyboard.decide(record: later, layout: .split) == .panelTerminal)
        #expect(TerminalLaunchKeyboard.decide(record: nil, layout: .split) == .panelTerminal)
    }

    @Test func aSelectionOrAMoveClaimEndsTheHold() async throws {
        remember(editorHadKeyboard: true)
        let viewModel = await openPanel()
        let held = try #require(viewModel.selectedTab)
        viewModel.claimFocus(tabID: held.id)
        #expect(viewModel.mayTakeFocus(tabID: held.id), "a claim for the held tab decides")
        viewModel.focusClaimTabID = nil
        #expect(!viewModel.mayTakeFocus(tabID: held.id))
        let other = try #require(viewModel.tabs.first { $0.id != held.id })
        viewModel.select(id: other.id)
        viewModel.select(id: held.id)
        #expect(viewModel.mayTakeFocus(tabID: held.id), "the user's selection shows it with the keyboard")
    }

    @Test func aClickIntoTheHeldTerminalEndsTheHold() async throws {
        remember(editorHadKeyboard: true)
        let viewModel = await openPanel()
        let held = try #require(viewModel.selectedTab)
        let other = try #require(viewModel.tabs.first { $0.id != held.id })
        viewModel.updateFocus(tabID: other.id, isFocused: true)
        #expect(!viewModel.mayTakeFocus(tabID: held.id), "another terminal's focus keeps the hold")
        viewModel.updateFocus(tabID: held.id, isFocused: true) // The user clicks into the held terminal.
        viewModel.updateFocus(tabID: held.id, isFocused: false) // ⌘T: the new tab takes the keyboard from it.
        #expect(viewModel.mayTakeFocus(tabID: held.id), "shown again, it takes the keyboard again")
    }

    @Test func aNewTabEndsTheHoldSoClosingItHandsTheKeyboardBack() async throws {
        remember(editorHadKeyboard: true)
        let viewModel = await openPanel()
        let held = try #require(viewModel.selectedTab)
        let opened = try #require(viewModel.openTab(workingDirectory: nil)) // ⌘T.
        viewModel.closeTab(id: opened.id)
        #expect(viewModel.selectedTabID == held.id)
        #expect(viewModel.mayTakeFocus(tabID: held.id), "the selection shown again takes the keyboard")
    }

    @Test func everyRecordSaysWhetherAnEditorTabHadTheKeyboard() async {
        let viewModel = await openPanel()
        viewModel.launchKeyboard.editorHasKeyboard = { true }
        viewModel.newTab()
        #expect(stored?.editorHadKeyboard == true)
        viewModel.launchKeyboard.editorHasKeyboard = { false }
        viewModel.newTab()
        #expect(stored?.editorHadKeyboard == false)
    }
}
