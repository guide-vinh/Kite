import CoreKit
import Foundation
@testable import Kite
import Observation
import os
import Testing

/// Step 52 through the real registry and terminal panels (fake sessions, a fake reader, fake clocks): the probe round
/// reads each agent tab's facts only while the feed is wanted, keeps them on the tab (written only on a change), takes
/// the process start as the tab's seen time, and the last output is stamped without a redraw.
@MainActor
struct MenuBarAgentFactsTests {
    @MainActor
    private final class Clock {
        var now = ContinuousClock.now
        let wall = Date(timeIntervalSinceReferenceDate: 800_000_000)
        var wanted = true
    }

    private let harbor = ProjectWindowsFixture.harbor
    private let clock = Clock()
    private let reader = FakeAgentSessionFactsReader()
    private static let folder = URL(filePath: "/Developer/harbor/sub", directoryHint: .isDirectory)
    private static let resumeID = "0b6f2c1e-4a1d-4c3e-9a51-7d2f3e8b9c10"

    /// Harbor with two tabs: the first runs Claude Code (pid 42, started five minutes ago), the second a shell.
    private func opened() async throws -> (ProjectWindowsFixture, [FakeTerminalSession]) {
        let sessions = [FakeTerminalSession(title: "◐ fix the login"), FakeTerminalSession(title: "zsh")]
        let fixture = ProjectWindowsFixture(sessions: sessions)
        _ = fixture.window([harbor])
        let clock = clock
        try #require(fixture.workspace(harbor)).terminal.agentHooks.clock = { clock.now }
        fixture.workspaces.agentFacts = TerminalAgentFactsFeed(
            reader: reader, wallClock: { clock.wall }, isWanted: { clock.wanted }
        )
        await fixture.startTerminal(harbor)
        try #require(fixture.workspace(harbor)).terminal.newTab()
        sessions[0].foregroundActivityResult = .running(processNames: ["claude"])
        sessions[0].agentProcessResult = AgentProcessIdentity(
            pid: 42, startedAt: clock.wall.addingTimeInterval(-300), kind: .claude
        )
        sessions[0].shellWorkingDirectoryResult = Self.folder
        sessions[1].foregroundActivityResult = .running(processNames: ["vim"])
        return (fixture, sessions)
    }

    private func pollRound(_ fixture: ProjectWindowsFixture) async {
        _ = await fixture.workspaces.terminalActivities(for: harbor)
    }

    @Test func aRoundReadsTheAgentTabsFactsAndItsProcessStart() async throws {
        let (fixture, sessions) = try await opened()
        let facts = AgentSessionFacts(status: .waiting(.permission), model: "claude-opus-5-5")
        reader.setFacts(facts, pid: 42)
        await pollRound(fixture)
        let tab = try #require(fixture.workspace(harbor)?.terminal.tabs.first)
        #expect(tab.agentFacts == facts)
        #expect(tab.agentSeenSince == clock.now - .seconds(300), "the process start, not the round")
        #expect(reader.reads.map(\.workingDirectory) == [Self.folder])
        #expect(sessions[1].agentProcessCount == 0, "a tab without an agent is not asked")
        let row = try #require(fixture.workspaces.menuBarProjects.first?.agentTabs.first)
        #expect(row.facts == facts)
        fixture.close()
    }

    /// G4: the facts round already gave the session id, so nothing more is read once the menu bar is off.
    @Test func nothingIsReadWhileTheMenuBarIsOff() async throws {
        let (fixture, sessions) = try await opened()
        reader.setFacts(AgentSessionFacts(status: .idle, sessionID: Self.resumeID), pid: 42)
        await pollRound(fixture)
        let tab = try #require(fixture.workspace(harbor)?.terminal.tabs.first)
        #expect(tab.agentFacts != nil)
        clock.wanted = false
        await pollRound(fixture)
        #expect(tab.agentFacts == nil, "facts are dropped once not wanted")
        #expect(reader.reads.count == 1)
        #expect(reader.idReads.isEmpty, "the id is known")
        #expect(sessions[0].agentProcessCount == 1)
        fixture.close()
    }

    /// G4: with the menu bar icon off and no board, an agent tab's session id is still read, alone and only until it
    /// is known, and written with the tab's record; no facts are read and a tab without an agent is not asked.
    @Test func theResumeIDIsReadAloneWhileTheMenuBarIsOff() async throws {
        clock.wanted = false
        let (fixture, sessions) = try await opened()
        reader.setFacts(AgentSessionFacts(status: .idle, sessionID: Self.resumeID), pid: 42)
        await pollRound(fixture)
        let tab = try #require(fixture.workspace(harbor)?.terminal.tabs.first)
        #expect(tab.agentFacts == nil)
        #expect(reader.reads.isEmpty, "no facts read")
        #expect(reader.idReads.map(\.workingDirectory) == [Self.folder])
        #expect(tab.runningAgent == TerminalAgentResume(kind: .claude, sessionID: Self.resumeID))
        #expect(sessions[1].agentProcessCount == 0, "a tab without an agent is not asked")
        await pollRound(fixture)
        #expect(reader.idReads.count == 1, "read once, then known")
        fixture.close()
    }

    @Test func unchangedFactsAndOutputDoNotRedraw() async throws {
        let (fixture, sessions) = try await opened()
        reader.setFacts(AgentSessionFacts(status: .working, currentTool: "Bash"), pid: 42)
        await pollRound(fixture)
        let changed = FactsChangeFlag()
        withObservationTracking {
            _ = fixture.workspaces.menuBarProjects
        } onChange: {
            changed.set()
        }
        await pollRound(fixture)
        clock.now += .seconds(3)
        sessions[0].simulateAgentSignal(.output)
        #expect(!changed.isSet, "the same facts and a chunk of output change nothing observed")
        let tab = try #require(fixture.workspace(harbor)?.terminal.tabs.first)
        #expect(tab.lastOutputAt == clock.now)
        reader.setFacts(AgentSessionFacts(status: .idle), pid: 42)
        await pollRound(fixture)
        #expect(changed.isSet, "new facts redraw")
        fixture.close()
    }

    /// G6: the probe rounds feed the tab's context series on the hooks' clock: one sample per interval at most, the
    /// row's sparkline ends at the current value, and a new agent process (a resumed session) starts a fresh series.
    @Test func roundsSampleTheContextOverTimeAndANewAgentStartsOver() async throws {
        let (fixture, sessions) = try await opened()
        let read = { (used: Int) in
            reader.setFacts(
                AgentSessionFacts(status: .idle, context: AgentContextUsage(usedTokens: used, windowTokens: 200_000)),
                pid: 42
            )
        }
        let tab = try #require(fixture.workspace(harbor)?.terminal.tabs.first)
        read(40000)
        await pollRound(fixture)
        clock.now += .seconds(2)
        read(60000)
        await pollRound(fixture)
        #expect(tab.contextSamples.map(\.usage.usedTokens) == [40000], "within the interval")
        let project = try #require(fixture.workspaces.menuBarProjects.first)
        let facts = try #require(project.agentTabs.first)
        let row = MenuBarSessionRow(
            project: project, tab: facts, moment: MenuBarMoment(instant: clock.now, date: clock.wall)
        )
        #expect(row.contextHistory == [0.2, 0.3], "the line ends at the current value")
        clock.now += Timing.agentContextSampleInterval
        await pollRound(fixture)
        #expect(tab.contextSamples.map(\.usage.usedTokens) == [40000, 60000])
        reader.setFacts(
            AgentSessionFacts(status: .idle, context: AgentContextUsage(usedTokens: 10000, windowTokens: 200_000)),
            pid: 77
        )
        sessions[0].agentProcessResult = AgentProcessIdentity(
            pid: 77, startedAt: clock.wall.addingTimeInterval(-5), kind: .claude
        )
        clock.now += .seconds(2)
        await pollRound(fixture)
        #expect(tab.contextSamples.map(\.usage.usedTokens) == [10000], "a fresh series")
        clock.wanted = false
        await pollRound(fixture)
        #expect(tab.contextSamples.count == 1, "kept while the facts are not read")
        sessions[0].foregroundActivityResult = .idle
        await pollRound(fixture)
        #expect(tab.contextSamples.isEmpty, "the agent ended")
        fixture.close()
    }

    @Test func anEndedAgentForgetsItsFacts() async throws {
        let (fixture, sessions) = try await opened()
        reader.setFacts(AgentSessionFacts(status: .idle), pid: 42)
        await pollRound(fixture)
        sessions[0].foregroundActivityResult = .idle
        await pollRound(fixture)
        let tab = try #require(fixture.workspace(harbor)?.terminal.tabs.first)
        #expect(tab.agentFacts == nil)
        sessions[0].foregroundActivityResult = .running(processNames: ["claude"])
        sessions[0].agentProcessResult = nil
        await pollRound(fixture)
        #expect(tab.agentFacts == nil, "no agent process named: no facts")
        fixture.close()
    }
}

/// Thread-safe flag set from an observation `onChange` callback.
private final class FactsChangeFlag: Sendable {
    private let storage = OSAllocatedUnfairLock(initialState: false)

    var isSet: Bool {
        storage.withLock { $0 }
    }

    func set() {
        storage.withLock { $0 = true }
    }
}
