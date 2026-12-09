import CoreKit
import Foundation
@testable import Kite
import Testing

/// UPDATEWAIT: which terminal tabs hold an update relaunch. The idle shell never does; any other foreground job does;
/// Claude Code or Codex only while it runs a command of its own (not while idle at its prompt).
@MainActor
struct UpdateWaitBusyRuleTests {
    private let fixture = TerminalTestFixture()
    private static let job = TerminalForegroundActivity.running(processNames: ["bash", "sleep"])
    private static let claude = TerminalForegroundActivity.running(processNames: ["claude"], includesClaude: true)
    private static let codex = TerminalForegroundActivity.running(processNames: ["codex"], includesCodex: true)

    @Test func theIdleShellNeverBlocks() {
        #expect(!TerminalTabsViewModel.blocksUpdate(.idle, agentRunsCommand: false))
        #expect(!TerminalTabsViewModel.blocksUpdate(.idle, agentRunsCommand: true))
    }

    @Test func aJobThatIsNotAnAgentBlocks() {
        #expect(TerminalTabsViewModel.blocksUpdate(Self.job, agentRunsCommand: false))
        #expect(TerminalTabsViewModel.blocksUpdate(.running(processNames: []), agentRunsCommand: false))
    }

    @Test func anAgentAtItsPromptDoesNotBlock() {
        #expect(!TerminalTabsViewModel.blocksUpdate(Self.claude, agentRunsCommand: false))
        #expect(!TerminalTabsViewModel.blocksUpdate(Self.codex, agentRunsCommand: false))
        let byName = TerminalForegroundActivity.running(processNames: ["claude"])
        #expect(!TerminalTabsViewModel.blocksUpdate(byName, agentRunsCommand: false))
    }

    @Test func anAgentRunningACommandBlocks() {
        #expect(TerminalTabsViewModel.blocksUpdate(Self.claude, agentRunsCommand: true))
        #expect(TerminalTabsViewModel.blocksUpdate(Self.codex, agentRunsCommand: true))
    }

    @Test func theTabsAreProbedWithTheRule() async throws {
        let viewModel = await fixture.makeActivatedViewModel()
        viewModel.newTab()
        viewModel.newTab()
        let sessions = try viewModel.tabs.map { try #require(fixture.session(of: $0)) }
        try #require(sessions.count == 3)
        sessions[0].foregroundActivityResult = Self.claude // Idle agent: not busy.
        sessions[1].foregroundActivityResult = Self.claude
        sessions[1].runsDetachedCommandResult = true // The agent runs a script: busy.
        sessions[2].foregroundActivityResult = Self.job // `sleep 600`: busy.
        let busy = await viewModel.updateBusyTabs()
        #expect(busy.map(\.tabID) == [viewModel.tabs[1].id, viewModel.tabs[2].id])
        #expect(busy.map(\.processNames) == [["claude"], ["bash", "sleep"]])
    }

    /// FIXBASICS: the shell at its prompt with a background job (`sleep 600 &`) holds the relaunch, which would end it.
    @Test func aShellWithABackgroundJobBlocks() async throws {
        let viewModel = await fixture.makeActivatedViewModel()
        let session = try #require(viewModel.tabs.first.flatMap { fixture.session(of: $0) })
        session.shellJobsResult = .running(processNames: ["sleep"])
        let busy = await viewModel.updateBusyTabs()
        #expect(busy.map(\.processNames) == [["sleep"]])
    }
}
