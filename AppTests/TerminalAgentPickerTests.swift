import CoreKit
import Foundation
@testable import Kite
import Testing

/// Step 50 A2 in the view model (fake sessions, a scripted tool check): the sparkle's menu lists what the login shell
/// can run, picking an agent starts it and remembers it, the sparkle and the shortcut path (`newAISession()` /
/// `startAISession()`) then start the last-used agent, and the tool check and notice work for each choice.
@MainActor
struct TerminalAgentPickerTests {
    private let fixture = TerminalTestFixture()

    private func makeViewModel() async -> TerminalTabsViewModel {
        await fixture.makeActivatedViewModel()
    }

    /// The command the selected tab's session was started with.
    private func startedCommand(in viewModel: TerminalTabsViewModel) -> String? {
        fixture.session(of: viewModel.selectedTab)?.configuration?.startupCommand
    }

    private func waitForTab(_ count: Int, in viewModel: TerminalTabsViewModel) async -> Bool {
        await waitUntil { viewModel.tabs.count == count && !viewModel.isCheckingAITool }
    }

    @Test func theMenuListsOnlyFoundToolsAsEnabled() async {
        fixture.aiToolLocator.results = ["claude": .found, "codex": .notFound]
        let viewModel = await makeViewModel()
        #expect(viewModel.agentMenuItems.allSatisfy { $0.state != .notFound }, "nothing checked yet: all offered")
        await viewModel.refreshAgentAvailability()
        #expect(Set(fixture.aiToolLocator.checkedNames) == ["claude", "codex"])
        let items = viewModel.agentMenuItems
        #expect(items.map(\.agent) == [.claudeCode, .codex, .custom])
        #expect(items.map(\.state) == [.available, .notFound, .notSet])
    }

    /// Before the environment is ready nothing is asked.
    @Test func availabilityWaitsForTheEnvironment() async {
        let viewModel = fixture.makeViewModel()
        await viewModel.refreshAgentAvailability()
        #expect(fixture.aiToolLocator.checkedNames.isEmpty)
    }

    @Test func pickingAnAgentStartsItAndMakesItTheLastUsedOne() async {
        let viewModel = await makeViewModel()
        let before = viewModel.tabs.count
        viewModel.pickAgent(.codex)
        #expect(await waitForTab(before + 1, in: viewModel))
        #expect(startedCommand(in: viewModel) == "codex")
        #expect(fixture.settings.value(for: AppSettings.aiLastUsedAgent) == .codex)
        #expect(viewModel.sparkleAgent == .codex)
        #expect(viewModel.agentMenuItems.first { $0.isSparkleAgent }?.agent == .codex)
    }

    /// The sparkle, the File menu item and ⇧⌘T all call `newAISession()`: it starts the last-used agent.
    @Test func theShortcutPathStartsTheLastUsedAgent() async {
        let viewModel = await makeViewModel()
        viewModel.pickAgent(.codex)
        #expect(await waitForTab(2, in: viewModel))
        viewModel.newAISession()
        #expect(await waitForTab(3, in: viewModel))
        #expect(startedCommand(in: viewModel) == "codex")
    }

    /// Persisted: a new window (a new view model over the same store, as after a relaunch) starts the same agent.
    @Test func theLastUsedAgentSurvivesANewWindow() async {
        let first = await makeViewModel()
        first.pickAgent(.codex)
        #expect(await waitForTab(2, in: first))
        let second = fixture.makeViewModel()
        await second.activate()
        await second.startAISession()
        #expect(startedCommand(in: second) == "codex")
    }

    @Test func theDefaultFromSettingsStartsWhenNoneWasPicked() async {
        fixture.settings.set(.codex, for: AppSettings.aiDefaultAgent)
        let viewModel = await makeViewModel()
        await viewModel.startAISession()
        #expect(startedCommand(in: viewModel) == "codex")
        #expect(fixture.settings.value(for: AppSettings.aiLastUsedAgent) == nil, "a sparkle click picks nothing")
    }

    @Test func customStartsTheCustomCommand() async {
        fixture.settings.set("kite-tool --flag", for: AppSettings.aiSessionCommand)
        fixture.settings.set(.codex, for: AppSettings.aiDefaultAgent)
        let viewModel = await makeViewModel()
        viewModel.pickAgent(.custom)
        #expect(await waitForTab(2, in: viewModel))
        #expect(startedCommand(in: viewModel) == "kite-tool --flag")
        #expect(fixture.aiToolLocator.checkedNames == ["kite-tool"])
    }

    /// A disabled item (Custom without a command, a tool not found) starts nothing and is not remembered.
    @Test func aDisabledItemDoesNothing() async {
        fixture.aiToolLocator.results = ["codex": .notFound]
        let viewModel = await makeViewModel()
        await viewModel.refreshAgentAvailability()
        let before = viewModel.tabs.count
        viewModel.pickAgent(.custom)
        viewModel.pickAgent(.codex)
        try? await Task.sleep(for: .milliseconds(50)) // Room for a start that must not come.
        #expect(viewModel.tabs.count == before)
        #expect(fixture.settings.value(for: AppSettings.aiLastUsedAgent) == nil)
    }

    /// The tool check and its notice keep working for each choice: a last-used Codex that is gone opens a plain shell
    /// and names `codex`; its answer also updates the menu.
    @Test func aLastUsedAgentThatIsGoneShowsTheNotice() async {
        fixture.settings.set(.codex, for: AppSettings.aiLastUsedAgent)
        fixture.aiToolLocator.results = ["codex": .notFound]
        let viewModel = await makeViewModel()
        await viewModel.startAISession()
        #expect(viewModel.aiSessionNotice == .toolNotFound(name: "codex"))
        #expect(fixture.session(of: viewModel.selectedTab)?.typesStartupCommand == false)
        #expect(viewModel.agentMenuItems[1].state == .notFound)
    }

    /// A change in Settings shows on the sparkle at the next re-read (the pointer coming to it).
    @Test func refreshingTheSelectionFollowsSettings() async {
        let viewModel = await makeViewModel()
        viewModel.refreshAgentSelection()
        #expect(viewModel.sparkleAgent == .claudeCode)
        fixture.settings.set(.codex, for: AppSettings.aiDefaultAgent)
        #expect(viewModel.sparkleAgent == .claudeCode, "as last read")
        viewModel.refreshAgentSelection()
        #expect(viewModel.sparkleAgent == .codex)
    }
}
