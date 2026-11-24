import CoreKit
import Foundation
@testable import Kite
import Testing

/// Step 52, the coordinator's tab (`TerminalTabsViewModel+Coordinator`): it types the given line through New AI
/// Session's flow, is tagged `agent-tong`, is selected instead of opened again while it lives, never touches the agent
/// choice, and waits for the environment instead of dropping the request.
@MainActor
struct TerminalCoordinatorSessionTests {
    private static let line = "claude --name agent-tong --add-dir /projects/app"
    private let fixture = TerminalTestFixture()

    private func command(of tab: TerminalTab?) -> String? {
        fixture.session(of: tab)?.configuration?.startupCommand
    }

    @Test func theLineIsTypedInATaggedTab() async {
        let viewModel = await fixture.makeActivatedViewModel()
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(command(of: viewModel.selectedTab) == Self.line)
        #expect(viewModel.selectedTab?.claudeSessionName == CoordinatorHub.sessionName)
        #expect(viewModel.coordinatorTab?.id == viewModel.selectedTab?.id)
        #expect(fixture.aiToolLocator.checkedNames == ["claude"])
    }

    @Test func aRunningCoordinatorTabIsSelectedInsteadOfOpeningAnother() async throws {
        let viewModel = await fixture.makeActivatedViewModel()
        await viewModel.startCoordinatorSession(line: Self.line)
        let coordinator = try #require(viewModel.coordinatorTab)
        viewModel.openTab(workingDirectory: nil)
        let count = viewModel.tabs.count
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(viewModel.tabs.count == count)
        #expect(viewModel.selectedTabID == coordinator.id)
    }

    @Test func aClosedCoordinatorTabIsOpenedAgain() async throws {
        let viewModel = await fixture.makeActivatedViewModel()
        await viewModel.startCoordinatorSession(line: Self.line)
        let first = try #require(viewModel.coordinatorTab)
        viewModel.closeTab(id: first.id)
        await viewModel.startCoordinatorSession(line: Self.line)
        let second = try #require(viewModel.coordinatorTab)
        #expect(second.id != first.id)
    }

    @Test func theAgentChoiceIsNeitherReadNorWritten() async {
        fixture.settings.set(.codex, for: AppSettings.aiLastUsedAgent)
        fixture.settings.set(.custom, for: AppSettings.aiDefaultAgent)
        let viewModel = await fixture.makeActivatedViewModel()
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(command(of: viewModel.selectedTab) == Self.line)
        #expect(fixture.settings.value(for: AppSettings.aiLastUsedAgent) == .codex)
        #expect(fixture.settings.value(for: AppSettings.aiDefaultAgent) == .custom)
    }

    /// A workspace that has just opened: the request waits for the login shell instead of being dropped.
    @Test func itWaitsForTheEnvironment() async {
        let fixture = TerminalTestFixture(suspendsUntilReleased: true)
        let viewModel = fixture.makeViewModel()
        let load = Task { await fixture.loader.load() }
        let start = Task { await viewModel.startCoordinatorSession(line: Self.line) }
        #expect(viewModel.tabs.isEmpty)
        await fixture.environmentProvider.release()
        await load.value
        await start.value
        #expect(viewModel.coordinatorTab != nil)
        #expect(fixture.session(of: viewModel.coordinatorTab)?.configuration?.startupCommand == Self.line)
    }

    @Test func aToolThatIsNotFoundTypesNothingAndSaysSo() async {
        fixture.aiToolLocator.result = .notFound
        let viewModel = await fixture.makeActivatedViewModel()
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(fixture.session(of: viewModel.selectedTab)?.typesStartupCommand == false)
        #expect(viewModel.aiSessionNotice == .toolNotFound(name: "claude"))
        // Review 52 #3: the tab runs no coordinator, so it is untagged and the next launch opens a typed tab.
        #expect(viewModel.coordinatorTab == nil)
        fixture.aiToolLocator.result = .found
        let before = viewModel.tabs.count
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(viewModel.tabs.count == before + 1)
        #expect(fixture.session(of: viewModel.coordinatorTab)?.typesStartupCommand == true)
    }

    @Test func nothingOpensAfterTheWorkspaceClosed() async {
        let viewModel = await fixture.makeActivatedViewModel()
        viewModel.terminateAll()
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(viewModel.tabs.isEmpty)
    }
}
