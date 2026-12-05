import CoreKit
import Foundation
@testable import Kite
import TerminalKit
import Testing

/// Step 50 W4: a click on a notification, through the centre to the router (fakes): Kite comes forward; the tab's
/// project becomes active in its window, the window comes forward, the tab is selected and the Terminal tool window
/// asked for focus. A closed tab or project: Kite only.
@MainActor
struct TerminalNotificationRouterTests {
    private final class Calls {
        var activations = 0
        var fronted: [ProjectWindowID] = []
    }

    private let harbor = ProjectWindowsFixture.harbor
    private let meadow = ProjectWindowsFixture.meadow

    private func routed() async throws -> (
        ProjectWindowsFixture,
        ProjectWindowID,
        Calls,
        TerminalAttentionCenter,
        FakeLocalNotificationPoster
    ) {
        let fixture = ProjectWindowsFixture(sessions: [FakeTerminalSession(), FakeTerminalSession(), .init()])
        let id = fixture.window([meadow, harbor]) // Harbor active.
        await fixture.startTerminal(meadow)
        await fixture.startTerminal(harbor)
        try #require(fixture.workspace(meadow)).terminal.newTab()
        let calls = Calls()
        let router = TerminalNotificationRouter(
            windows: fixture.windows, workspaces: fixture.workspaces, bringForward: { calls.fronted.append($0) },
            activateApp: { calls.activations += 1 }
        )
        let poster = FakeLocalNotificationPoster()
        let center = TerminalAttentionCenter(
            poster: poster, badge: FakeDockBadge(), store: fixture.store, logger: WorkspaceFixture.logger
        )
        center.onOpen = { router.open($0) }
        return (fixture, id, calls, center, poster)
    }

    @Test func aClickBringsTheProjectWindowAndTab() async throws {
        let (fixture, id, calls, center, poster) = try await routed()
        let meadowWorkspace = try #require(fixture.workspace(meadow))
        let tab = try #require(meadowWorkspace.terminal.tabs.first)
        try meadowWorkspace.terminal.select(id: #require(meadowWorkspace.terminal.tabs.last).id)
        meadowWorkspace.toolWindows.hide(.terminal)
        let focusRequests = meadowWorkspace.toolWindows.focusRequest(for: .terminal)

        poster.simulateClick(TerminalNotificationTarget(project: meadow, tab: tab.id).userInfo)
        #expect(calls.activations == 1)
        #expect(fixture.windows.activeProject(in: id) == meadow)
        #expect(calls.fronted == [id])
        #expect(meadowWorkspace.terminal.selectedTabID == tab.id)
        #expect(meadowWorkspace.toolWindows.isVisible(.terminal))
        #expect(meadowWorkspace.toolWindows.focusRequest(for: .terminal) == focusRequests + 1)
        withExtendedLifetime(center) {} // The app keeps its centre; the poster's handler holds it weakly.
        fixture.close()
    }

    @Test func aClosedTabOnlyActivatesKite() async throws {
        let (fixture, id, calls, center, poster) = try await routed()
        poster.simulateClick(TerminalNotificationTarget(project: meadow, tab: UUID()).userInfo)
        #expect(calls.activations == 1)
        #expect(calls.fronted.isEmpty)
        #expect(fixture.windows.activeProject(in: id) == harbor)
        withExtendedLifetime(center) {} // The app keeps its centre; the poster's handler holds it weakly.
        fixture.close()
    }

    @Test func aClosedProjectOrForeignUserInfoOnlyActivatesKite() async throws {
        let (fixture, _, calls, center, poster) = try await routed()
        let lantern = ProjectWindowsFixture.lantern
        poster.simulateClick(TerminalNotificationTarget(project: lantern, tab: UUID()).userInfo)
        poster.simulateClick(["something": "else"])
        #expect(calls.activations == 2)
        #expect(calls.fronted.isEmpty)
        withExtendedLifetime(center) {} // The app keeps its centre; the poster's handler holds it weakly.
        fixture.close()
    }

    /// ATTENTION F1 (hosted run 47575512631, two windows): a jump to a tab is a look at it, also when the tab counted
    /// as in view already (a bell there with Reduce Motion leaves "Bell rang", which the board and the menu bar read as
    /// Needs you). Before, only a tab coming into view lost its marks, so this one kept them after the jump.
    @Test func aJumpClearsTheMarksOfATabThatWasInViewAlready() async throws {
        let (fixture, _, _, center, poster) = try await routed()
        let harborWorkspace = try #require(fixture.workspace(harbor))
        let tab = try #require(harborWorkspace.terminal.tabs.first)
        tab.ringBell(visibility: .inView, reduceMotion: true, now: .now)
        tab.updateAgent(now: .now) { $0.raiseAttention() }
        #expect(tab.bell.isMarked && tab.agentTracker.needsAttention)

        poster.simulateClick(TerminalNotificationTarget(project: harbor, tab: tab.id).userInfo)
        #expect(!tab.bell.isMarked, "the bell mark goes")
        #expect(!tab.agentTracker.needsAttention, "the tab no longer needs the user")
        #expect(harborWorkspace.terminal.tabsNeedingAttention == 0)
        withExtendedLifetime(center) {} // The app keeps its centre; the poster's handler holds it weakly.
        fixture.close()
    }
}
