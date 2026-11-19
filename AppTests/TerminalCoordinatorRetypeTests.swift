import CoreKit
import Foundation
@testable import Kite
import Testing

/// HUB-C: the coordinator's tab once its `claude` is gone. Coordinator types the line again in that tab when its shell
/// is idle (after `claude` quit, or in a restored tab), and never while another program runs there or while the tab's
/// own start may still be on its way. The session tags come back with the restored tabs.
@MainActor
struct TerminalCoordinatorRetypeTests {
    private static let line = "claude --name agent-tong --add-dir /projects/app"
    private static let claudeRunning = TerminalForegroundActivity.running(
        processNames: ["claude"], includesClaude: true
    )
    private let fixture = TerminalTestFixture()

    /// A panel with the coordinator's tab, whose `claude` the probe has seen and which has then quit.
    private func panelWhoseClaudeQuit() async throws -> (TerminalTabsViewModel, FakeTerminalSession) {
        let viewModel = await fixture.makeActivatedViewModel()
        await viewModel.startCoordinatorSession(line: Self.line)
        let session = try #require(fixture.session(of: viewModel.coordinatorTab))
        session.foregroundActivityResult = Self.claudeRunning
        await viewModel.startCoordinatorSession(line: Self.line) // Seen running: selected, nothing typed.
        #expect(session.typedLines.isEmpty)
        session.foregroundActivityResult = .idle
        return (viewModel, session)
    }

    @Test func afterClaudeQuitTheLineIsTypedAgainInTheSameTab() async throws {
        let (viewModel, session) = try await panelWhoseClaudeQuit()
        let count = viewModel.tabs.count
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(session.typedLines == [Self.line])
        #expect(viewModel.tabs.count == count)
        #expect(viewModel.selectedTabID == viewModel.coordinatorTab?.id)
    }

    @Test func aSecondTriggerRightAfterTypesNothingMore() async throws {
        let (viewModel, session) = try await panelWhoseClaudeQuit()
        await viewModel.startCoordinatorSession(line: Self.line)
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(session.typedLines == [Self.line])
    }

    @Test func nothingIsTypedWhileAnotherProgramRuns() async throws {
        let (viewModel, session) = try await panelWhoseClaudeQuit()
        session.foregroundActivityResult = .running(processNames: ["vim"])
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(session.typedLines.isEmpty)
        #expect(viewModel.selectedTabID == viewModel.coordinatorTab?.id)
    }

    @Test func aTabWhoseStartIsStillOnItsWayIsOnlySelected() async throws {
        let viewModel = await fixture.makeActivatedViewModel()
        await viewModel.startCoordinatorSession(line: Self.line)
        let session = try #require(fixture.session(of: viewModel.coordinatorTab))
        await viewModel.startCoordinatorSession(line: Self.line) // Idle, but claude was never seen there.
        #expect(session.typedLines.isEmpty)
    }

    @Test func theRailProbeSeeingClaudeEndsTheWait() async throws {
        let viewModel = await fixture.makeActivatedViewModel()
        await viewModel.startCoordinatorSession(line: Self.line)
        let tab = try #require(viewModel.coordinatorTab)
        #expect(tab.isAwaitingAgent)
        viewModel.noteForegroundActivity([TerminalBusyTab(tabID: tab.id, title: "", processNames: ["claude"])])
        #expect(!tab.isAwaitingAgent)
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(fixture.session(of: tab)?.typedLines == [Self.line])
    }

    @Test func aToolThatIsNotFoundTypesNothingAndSaysSo() async throws {
        let (viewModel, session) = try await panelWhoseClaudeQuit()
        fixture.aiToolLocator.result = .notFound
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(session.typedLines.isEmpty)
        #expect(viewModel.aiSessionNotice == .toolNotFound(name: "claude"))
    }

    @Test func anExitedShellGetsNothing() async throws {
        let (viewModel, session) = try await panelWhoseClaudeQuit()
        session.simulateExit(.exited(0))
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(session.typedLines.isEmpty)
    }

    // MARK: Restored tabs

    private func remember(_ tabs: [TerminalTabRecord]) {
        let record = TerminalTabsRecord(project: fixture.projectRoot, tabs: tabs, selectedIndex: 0)
        fixture.settings.set([record], for: AppSettings.terminalOpenTabs)
    }

    private func restoredPanel() async -> TerminalTabsViewModel {
        await fixture.loader.load()
        let viewModel = fixture.makeViewModel(memory: fixture.memory())
        await viewModel.activate()
        return viewModel
    }

    @Test func aRestoredCoordinatorTabIsFoundAndGetsTheLine() async throws {
        remember([
            TerminalTabRecord(customName: nil, folder: nil),
            TerminalTabRecord(customName: nil, folder: nil, claudeSessionName: CoordinatorHub.sessionName),
        ])
        let viewModel = await restoredPanel()
        let tab = try #require(viewModel.coordinatorTab)
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(viewModel.tabs.count == 2)
        #expect(viewModel.selectedTabID == tab.id)
        #expect(fixture.session(of: tab)?.typedLines == [Self.line])
        viewModel.terminateAll()
    }

    @Test func restoredSupervisorNamesKeepTheNumberingGoing() async {
        remember([TerminalTabRecord(customName: nil, folder: nil, claudeSessionName: "kite")])
        let viewModel = await restoredPanel()
        await viewModel.startAISession(agent: .claudeCode)
        #expect(fixture.session(of: viewModel.selectedTab)?.configuration?.startupCommand == "claude --name kite-2")
        viewModel.terminateAll()
    }

    @Test func theSessionNameIsWrittenWithTheTab() async {
        let viewModel = await restoredPanel()
        await viewModel.startCoordinatorSession(line: Self.line)
        let stored = TerminalTabsRecord.record(
            for: fixture.projectRoot, in: fixture.settings.value(for: AppSettings.terminalOpenTabs)
        )
        #expect(stored?.tabs.map(\.claudeSessionName) == [nil, CoordinatorHub.sessionName])
        viewModel.terminateAll()
    }

    @Test func aVersion2RecordDecodesWithoutSessionNames() throws {
        let json = """
        [{"version":2,"project":"file:///projects/kite/",\
        "tabs":[{"customName":"logs","folder":null}],"selectedIndex":0}]
        """
        let records = try JSONDecoder().decode([TerminalTabsRecord].self, from: Data(json.utf8))
        #expect(records.first?.tabs.first?.claudeSessionName == nil)
        #expect(TerminalTabsRecord.readableVersions.contains(2))
    }
}
