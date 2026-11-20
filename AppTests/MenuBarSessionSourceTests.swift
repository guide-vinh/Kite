import CoreKit
import Foundation
@testable import Kite
import Testing

/// Step 51 through the real registry and terminal panels (fake sessions, a fake clock): only agent tabs are listed, in
/// rail and tab order; an agent that ends drops off; a bell reads "needs you"; the row time follows the state change,
/// else the round that first saw the agent; the front project and its New AI Session.
@MainActor
struct MenuBarSessionSourceTests {
    @MainActor
    private final class Clock {
        var now = ContinuousClock.now
    }

    private let harbor = ProjectWindowsFixture.harbor
    private let meadow = ProjectWindowsFixture.meadow
    private let clock = Clock()

    /// Meadow (two tabs) then Harbor (one tab, active) in one window; every panel on the fake clock.
    private func opened() async throws -> (ProjectWindowsFixture, [FakeTerminalSession]) {
        let sessions = [FakeTerminalSession(title: "m1"), FakeTerminalSession(title: "m2"), .init(title: "h1")]
        let fixture = ProjectWindowsFixture(sessions: sessions)
        _ = fixture.window([meadow, harbor])
        for url in [meadow, harbor] {
            let clock = clock
            try #require(fixture.workspace(url)).terminal.agentHooks.clock = { clock.now }
        }
        await fixture.startTerminal(meadow)
        try #require(fixture.workspace(meadow)).terminal.newTab()
        await fixture.startTerminal(harbor)
        return (fixture, sessions)
    }

    /// One poll round over every open project, as `ProjectRailActivityPoller` runs it.
    private func pollRound(_ fixture: ProjectWindowsFixture) async {
        for url in fixture.workspaces.openProjectURLs {
            _ = await fixture.workspaces.terminalActivities(for: url)
        }
    }

    @Test func onlyAgentTabsAreListedInRailAndTabOrder() async throws {
        let (fixture, sessions) = try await opened()
        sessions[0].foregroundActivityResult = .running(processNames: ["vim"])
        sessions[1].foregroundActivityResult = .running(processNames: ["codex"], includesCodex: true)
        sessions[2].foregroundActivityResult = .running(processNames: ["claude"])
        #expect(MenuBarSessionsSnapshot(projects: fixture.workspaces.menuBarProjects).isEmpty, "before any round")
        await pollRound(fixture)
        let snapshot = MenuBarSessionsSnapshot(projects: fixture.workspaces.menuBarProjects)
        #expect(snapshot.groups.map(\.projectName) == ["meadow", "harbor"])
        #expect(snapshot.rows.map(\.title) == ["m2", "h1"])
        #expect(snapshot.rows.map(\.agent) == [.codex, .claude])
        #expect(snapshot.iconState == .idle)
        fixture.close()
    }

    @Test func anEndedAgentDropsOff() async throws {
        let (fixture, sessions) = try await opened()
        sessions[1].foregroundActivityResult = .running(processNames: ["claude"])
        sessions[2].foregroundActivityResult = .running(processNames: ["claude"])
        await pollRound(fixture)
        #expect(MenuBarSessionsSnapshot(projects: fixture.workspaces.menuBarProjects).rows.count == 2)
        sessions[1].foregroundActivityResult = .idle
        await pollRound(fixture)
        #expect(MenuBarSessionsSnapshot(projects: fixture.workspaces.menuBarProjects).rows.map(\.title) == ["h1"])
        let tab = try #require(fixture.workspace(meadow)?.terminal.tabs.last)
        #expect(tab.agentSeenSince == nil, "the agent no longer runs")
        sessions[2].simulateExit(.exited(0))
        let rows = fixture.workspaces.menuBarProjects.flatMap(\.agentTabs)
        #expect(rows.isEmpty, "an exited shell drops at once")
        fixture.close()
    }

    @Test func aBellOrNeedsYouReadsNeedsYouAndWins() async throws {
        let (fixture, sessions) = try await opened()
        sessions[1].foregroundActivityResult = .running(processNames: ["claude"])
        sessions[2].foregroundActivityResult = .running(processNames: ["claude"])
        await pollRound(fixture)
        sessions[1].simulateAgentSignal(.progress(.set(percent: 40)))
        var snapshot = MenuBarSessionsSnapshot(projects: fixture.workspaces.menuBarProjects)
        #expect(snapshot.rows.map(\.state) == [.working(progress: 40), .idle])
        #expect(snapshot.iconState == .working)
        let meadowTerminal = try #require(fixture.workspace(meadow)).terminal
        try meadowTerminal.select(id: #require(meadowTerminal.tabs.first).id)
        sessions[1].simulateBell() // Its tab is no longer in view.
        snapshot = MenuBarSessionsSnapshot(projects: fixture.workspaces.menuBarProjects)
        #expect(snapshot.rows.first?.state == .needsYou)
        #expect(snapshot.iconState == .attention)
        fixture.close()
    }

    @Test func theTimeFollowsTheStateChangeElseTheFirstSighting() async throws {
        let (fixture, sessions) = try await opened()
        let seen = clock.now + .seconds(10)
        clock.now = seen
        sessions[2].foregroundActivityResult = .running(processNames: ["claude"])
        await pollRound(fixture)
        clock.now = seen + .seconds(30)
        await pollRound(fixture)
        #expect(fixture.workspaces.menuBarProjects.last?.agentTabs.first?.seenSince == seen, "the first round only")
        #expect(MenuBarSessionsSnapshot(projects: fixture.workspaces.menuBarProjects).rows.first?.since == seen)
        let working = seen + .seconds(60)
        clock.now = working
        sessions[2].simulateAgentSignal(.progress(.indeterminate))
        clock.now = working + .seconds(5)
        sessions[2].simulateAgentSignal(.output) // Same state: the time stays.
        #expect(MenuBarSessionsSnapshot(projects: fixture.workspaces.menuBarProjects).rows.first?.since == working)
        fixture.close()
    }

    @Test func theFrontProjectStartsTheNewSession() async throws {
        let (fixture, _) = try await opened()
        #expect(fixture.windows.frontProject == harbor)
        #expect(fixture.workspaces.canStartAISession(in: harbor))
        #expect(!fixture.workspaces.canStartAISession(in: ProjectWindowsFixture.lantern), "not open")
        fixture.close()
        #expect(!fixture.workspaces.canStartAISession(in: harbor), "closed")
        #expect(ProjectWindowsModel(store: nil, logger: WorkspaceFixture.logger).frontProject == nil)
    }
}
