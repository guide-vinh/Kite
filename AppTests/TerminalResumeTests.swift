import CoreKit
import Foundation
@testable import Kite
import Testing

/// G4, FR-TERM-94 and FR-TERM-95: a tab remembers the AI session running in it (kind from the probe, id from the
/// facts), the restored tab offers Resume (never started on its own), Resume types the session's line through the
/// tool check once the shell is idle, a missing or invalid id types the picker, and Resume AI Session… types the
/// picker in the selected tab. Fakes only; nothing reaches a shell.
@MainActor
struct TerminalResumeTests {
    private nonisolated static let id = "0b6f2c1e-4a1d-4c3e-9a51-7d2f3e8b9c10"
    private let fixture = TerminalTestFixture()

    private func remember(_ tabs: [TerminalTabRecord]) {
        let record = TerminalTabsRecord(project: fixture.projectRoot, tabs: tabs, selectedIndex: 0)
        fixture.settings.set([record], for: AppSettings.terminalOpenTabs)
    }

    private func restoredPanel(_ tabs: [TerminalTabRecord]) async -> TerminalTabsViewModel {
        remember(tabs)
        await fixture.loader.load()
        let viewModel = fixture.makeViewModel(memory: fixture.memory())
        await viewModel.activate()
        return viewModel
    }

    private var storedTabs: [TerminalTabRecord] {
        TerminalTabsRecord.record(
            for: fixture.projectRoot, in: fixture.settings.value(for: AppSettings.terminalOpenTabs)
        )?.tabs ?? []
    }

    private func record(_ agent: TerminalAgentResume?) -> TerminalTabRecord {
        TerminalTabRecord(customName: nil, folder: nil, agent: agent)
    }

    // MARK: The record

    @Test func aRunningAgentAndItsSessionIDAreRemembered() async throws {
        let viewModel = await restoredPanel([record(nil)])
        let tab = try #require(viewModel.tabs.first)
        let session = try #require(fixture.session(of: tab))
        viewModel.noteForegroundActivity([TerminalBusyTab(tabID: tab.id, title: "", processNames: ["claude"])])
        #expect(storedTabs.map(\.agent) == [TerminalAgentResume(kind: .claude)], "the kind at once, no id yet")
        session.agentProcessResult = AgentProcessIdentity(pid: 7, startedAt: Date(), kind: .claude)
        let reader = FakeAgentSessionFactsReader()
        reader.setFacts(AgentSessionFacts(status: .idle, sessionID: Self.id), pid: 7)
        await viewModel.refreshAgentFacts(using: TerminalAgentFactsFeed(reader: reader, isWanted: { true }))
        #expect(storedTabs.map(\.agent) == [TerminalAgentResume(kind: .claude, sessionID: Self.id)])
        reader.setFacts(AgentSessionFacts(status: .idle), pid: 7)
        await viewModel.refreshAgentFacts(using: TerminalAgentFactsFeed(reader: reader, isWanted: { true }))
        #expect(storedTabs.first?.agentSessionID == Self.id, "a round without an id keeps the known one")
        viewModel.noteForegroundActivity([])
        #expect(storedTabs.map(\.agent) == [nil], "the agent ended: nothing to resume")
        viewModel.terminateAll()
    }

    /// The menu bar icon off and no board (the feed not wanted): the id alone is read and the record still gets it.
    @Test func theRecordGetsTheIDWhileTheFactsAreNotWanted() async throws {
        let viewModel = await restoredPanel([record(nil)])
        let tab = try #require(viewModel.tabs.first)
        let session = try #require(fixture.session(of: tab))
        session.agentProcessResult = AgentProcessIdentity(pid: 9, startedAt: Date(), kind: .codex)
        viewModel.noteForegroundActivity([TerminalBusyTab(tabID: tab.id, title: "", processNames: ["codex"])])
        let reader = FakeAgentSessionFactsReader()
        reader.setFacts(AgentSessionFacts(sessionID: Self.id), pid: 9)
        let feed = TerminalAgentFactsFeed(reader: reader, isWanted: { false })
        await viewModel.refreshAgentFacts(using: feed)
        #expect(storedTabs.map(\.agent) == [TerminalAgentResume(kind: .codex, sessionID: Self.id)])
        #expect(reader.reads.isEmpty, "no facts")
        #expect(tab.agentFacts == nil)
        await viewModel.refreshAgentFacts(using: feed)
        #expect(reader.idReads.count == 1, "nothing more once the id is known")
        viewModel.terminateAll()
    }

    @Test func anotherAgentReplacesTheKnownSession() async throws {
        let viewModel = await restoredPanel([record(nil)])
        let tab = try #require(viewModel.tabs.first)
        tab.runningAgent = TerminalAgentResume(kind: .claude, sessionID: Self.id)
        viewModel.noteForegroundActivity([TerminalBusyTab(tabID: tab.id, title: "", processNames: ["codex"])])
        #expect(tab.runningAgent == TerminalAgentResume(kind: .codex))
        viewModel.terminateAll()
    }

    // MARK: The offer

    @Test func aRestoredAgentTabOffersResumeAndTypesNothingByItself() async {
        let offer = TerminalAgentResume(kind: .claude, sessionID: Self.id)
        let viewModel = await restoredPanel([record(offer), record(nil)])
        let tabs = viewModel.tabs
        #expect(viewModel.resumeOffer(ofTab: tabs[0].id) == offer)
        #expect(viewModel.resumeOffer(ofTab: tabs[1].id) == nil, "a tab that ran no agent offers nothing")
        #expect(fixture.session(of: tabs[0])?.typedLines == [])
        #expect(fixture.session(of: tabs[0])?.configuration?.startupCommand == nil, "a fresh shell, no command")
        #expect(storedTabs.map(\.agent) == [offer, nil], "an offer not taken is offered again next launch")
        viewModel.terminateAll()
    }

    @Test(arguments: [
        (TerminalAgentKind.claude, "claude --resume \(Self.id)"), (.codex, "codex resume \(Self.id)"),
    ])
    func resumeTypesTheSessionsLine(kind: TerminalAgentKind, line: String) async throws {
        let viewModel = await restoredPanel([record(TerminalAgentResume(kind: kind, sessionID: Self.id))])
        let tab = try #require(viewModel.tabs.first)
        await viewModel.resume(tabID: tab.id)
        #expect(fixture.session(of: tab)?.typedLines == [line])
        #expect(viewModel.resumeOffer(ofTab: tab.id) == nil, "the offer goes once typed")
        #expect(tab.resumeOffer == nil)
        #expect(storedTabs.map(\.agent) == [nil])
        viewModel.terminateAll()
    }

    @Test(arguments: [nil, "c0de2", "0b6f2c1e-4a1d-4c3e-9a51-7d2f3e8b9c10; touch x", "$(id)"] as [String?])
    func aMissingOrInvalidIDTypesThePicker(id: String?) async throws {
        let viewModel = await restoredPanel([record(TerminalAgentResume(kind: .claude, sessionID: id))])
        let tab = try #require(viewModel.tabs.first)
        await viewModel.resume(tabID: tab.id)
        #expect(fixture.session(of: tab)?.typedLines == ["claude --resume"])
        viewModel.terminateAll()
    }

    @Test func dismissHidesTheOfferAndForgetsIt() async throws {
        let viewModel = await restoredPanel([record(TerminalAgentResume(kind: .codex, sessionID: Self.id))])
        let tab = try #require(viewModel.tabs.first)
        viewModel.dismissResumeOffer(tabID: tab.id)
        #expect(viewModel.resumeOffer(ofTab: tab.id) == nil)
        #expect(storedTabs.map(\.agent) == [nil])
        await viewModel.resume(tabID: tab.id)
        #expect(fixture.session(of: tab)?.typedLines == [], "a dismissed offer types nothing")
        viewModel.terminateAll()
    }

    @Test func anAgentSeenInTheTabEndsTheOffer() async throws {
        let viewModel = await restoredPanel([record(TerminalAgentResume(kind: .claude, sessionID: Self.id))])
        let tab = try #require(viewModel.tabs.first)
        viewModel.noteForegroundActivity([TerminalBusyTab(tabID: tab.id, title: "", processNames: ["claude"])])
        #expect(viewModel.resumeOffer(ofTab: tab.id) == nil)
        viewModel.noteForegroundActivity([])
        #expect(viewModel.resumeOffer(ofTab: tab.id) == nil, "it does not come back when that agent ends")
        viewModel.terminateAll()
    }

    @Test func anExitedShellHidesTheOfferUntilItRestarts() async throws {
        let offer = TerminalAgentResume(kind: .claude, sessionID: Self.id)
        let viewModel = await restoredPanel([record(offer)])
        let tab = try #require(viewModel.tabs.first)
        fixture.session(of: tab)?.simulateExit(.exited(0))
        #expect(viewModel.resumeOffer(ofTab: tab.id) == nil, "the exit bar shows instead")
        viewModel.restart(id: tab.id)
        #expect(viewModel.resumeOffer(ofTab: tab.id) == offer)
        viewModel.terminateAll()
    }

    @Test func aBusyShellTypesNothingAndSaysSo() async throws {
        let viewModel = await restoredPanel([record(TerminalAgentResume(kind: .claude, sessionID: Self.id))])
        let tab = try #require(viewModel.tabs.first)
        let session = try #require(fixture.session(of: tab))
        session.foregroundActivityResult = .running(processNames: ["vim"])
        await viewModel.resume(tabID: tab.id)
        #expect(session.typedLines == [])
        #expect(viewModel.aiSessionNotice == .shellBusy)
        #expect(viewModel.resumeOffer(ofTab: tab.id) != nil, "the offer stays for a later try")
        viewModel.terminateAll()
    }

    @Test func aToolThatIsNotFoundTypesNothingAndSaysSo() async throws {
        let viewModel = await restoredPanel([record(TerminalAgentResume(kind: .codex, sessionID: Self.id))])
        let tab = try #require(viewModel.tabs.first)
        fixture.aiToolLocator.result = .notFound
        await viewModel.resume(tabID: tab.id)
        #expect(fixture.session(of: tab)?.typedLines == [])
        #expect(viewModel.aiSessionNotice == .toolNotFound(name: "codex"))
        #expect(viewModel.resumeOffer(ofTab: tab.id) != nil)
        viewModel.terminateAll()
    }

    @Test func aSecondClickWhileTheFirstChecksTypesOnce() async throws {
        let viewModel = await restoredPanel([record(TerminalAgentResume(kind: .claude, sessionID: Self.id))])
        let tab = try #require(viewModel.tabs.first)
        fixture.aiToolLocator.hold()
        let first = Task { await viewModel.resume(tabID: tab.id) }
        #expect(await Poll.until { viewModel.isCheckingAITool })
        await viewModel.resume(tabID: tab.id)
        #expect(viewModel.aiSessionNotice == nil, "the resume on its way says nothing")
        fixture.aiToolLocator.release()
        await first.value
        #expect(fixture.session(of: tab)?.typedLines == ["claude --resume \(Self.id)"])
        viewModel.terminateAll()
    }

    // MARK: Resume AI Session…

    @Test(arguments: [
        (AIAgentChoice?.none, "claude --resume"), (.claudeCode, "claude --resume"), (.codex, "codex resume"),
        (.custom, "claude --resume"),
    ])
    func theCommandTypesTheLastUsedAgentsPicker(lastUsed: AIAgentChoice?, line: String) async {
        fixture.settings.set(lastUsed, for: AppSettings.aiLastUsedAgent)
        let viewModel = await fixture.makeActivatedViewModel()
        #expect(viewModel.canResumeAISession)
        await viewModel.resumeAISession()
        #expect(fixture.session(of: viewModel.selectedTab)?.typedLines == [line])
        viewModel.terminateAll()
    }

    @Test func theCommandTypesThePickerOfTheOfferedAgent() async throws {
        fixture.settings.set(AIAgentChoice.claudeCode, for: AppSettings.aiLastUsedAgent)
        let viewModel = await restoredPanel([record(TerminalAgentResume(kind: .codex, sessionID: Self.id))])
        await viewModel.resumeAISession()
        let tab = try #require(viewModel.selectedTab)
        #expect(fixture.session(of: tab)?.typedLines == ["codex resume"], "the picker, never the id")
        #expect(viewModel.resumeOffer(ofTab: tab.id) == nil)
        viewModel.terminateAll()
    }

    @Test func theCommandIsDisabledWhileAnAgentRunsOrWithoutAShell() async throws {
        let viewModel = await fixture.makeActivatedViewModel()
        let tab = try #require(viewModel.selectedTab)
        viewModel.noteForegroundActivity([TerminalBusyTab(tabID: tab.id, title: "", processNames: ["codex"])])
        #expect(!viewModel.canResumeAISession)
        await viewModel.resumeAISession()
        #expect(fixture.session(of: tab)?.typedLines == [])
        viewModel.noteForegroundActivity([])
        #expect(viewModel.canResumeAISession)
        fixture.session(of: tab)?.simulateExit(.exited(0))
        #expect(!viewModel.canResumeAISession)
        viewModel.terminateAll()
    }
}
