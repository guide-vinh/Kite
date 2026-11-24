import CoreKit
import Foundation
@testable import Kite
import Testing

/// G3: the sessions board's Review through `TerminalNotificationRouter` (fakes): the tab's window comes forward with
/// its project active, the tab is selected first, then G2's Review Session Changes shows that tab's session; a closed
/// tab or project only brings Kite forward; whether a tab can be reviewed follows G2's target rules for that tab.
@MainActor
struct SessionsBoardRoutingTests {
    private final class Calls {
        var activations = 0
        var fronted: [ProjectWindowID] = []
    }

    private let harbor = ProjectWindowsFixture.harbor
    private let meadow = ProjectWindowsFixture.meadow

    /// Meadow (a repository) with two tabs in a window where Harbor is active; Meadow's git status is read.
    private func routed() async throws -> (ProjectWindowsFixture, ProjectWindowID, Calls, TerminalNotificationRouter) {
        let status = GitStatusFactory.status(root: meadow)
        let fixture = ProjectWindowsFixture(
            sessions: [FakeTerminalSession(), FakeTerminalSession(), .init()], gitResult: .success(status)
        )
        let id = fixture.window([meadow, harbor]) // Harbor active.
        await fixture.startTerminal(meadow)
        await fixture.startTerminal(harbor)
        let workspace = try #require(fixture.workspace(meadow))
        workspace.terminal.newTab()
        Task { await workspace.start() } // Ends when the workspace closes.
        #expect(await Poll.until {
            if case .ready = workspace.git.state {
                return true
            }
            return false
        })
        let calls = Calls()
        let router = TerminalNotificationRouter(
            windows: fixture.windows, workspaces: fixture.workspaces, bringForward: { calls.fronted.append($0) },
            activateApp: { calls.activations += 1 }
        )
        return (fixture, id, calls, router)
    }

    private func baseline(takenAfter seconds: Int) -> AISessionBaselineState {
        let now = ContinuousClock.now
        return .ready(AISessionBaseline(
            tree: FakeGitSnapshotService.tree("a"), excluded: [], folder: meadow, takenAfterStart: false,
            startedAt: now, takenAt: now + .seconds(seconds)
        ))
    }

    @Test func reviewSelectsTheTabThenShowsItsSession() async throws {
        let (fixture, id, calls, router) = try await routed()
        let workspace = try #require(fixture.workspace(meadow))
        let first = try #require(workspace.terminal.tabs.first)
        let last = try #require(workspace.terminal.tabs.last)
        first.sessionBaseline = baseline(takenAfter: 0)
        last.sessionBaseline = baseline(takenAfter: 10) // Newer, and selected: without the selection it would win.
        #expect(workspace.terminal.selectedTabID == last.id)

        let target = TerminalNotificationTarget(project: meadow, tab: first.id)
        #expect(router.reviewUnavailableReason(target) == nil)
        router.review(target)
        #expect(calls.activations == 1)
        #expect(fixture.windows.activeProject(in: id) == meadow)
        #expect(calls.fronted == [id])
        #expect(workspace.terminal.selectedTabID == first.id)
        #expect(workspace.sessionChanges.filter == .session)
        #expect(workspace.sessionChanges.target?.tabID == first.id)
        #expect(workspace.toolWindows.isVisible(.changes))
        fixture.close()
    }

    @Test func aClosedTabOrProjectOnlyActivatesKite() async throws {
        let (fixture, id, calls, router) = try await routed()
        router.review(TerminalNotificationTarget(project: meadow, tab: UUID()))
        router.review(TerminalNotificationTarget(project: ProjectWindowsFixture.lantern, tab: UUID()))
        #expect(calls.activations == 2)
        #expect(calls.fronted.isEmpty)
        #expect(fixture.windows.activeProject(in: id) == harbor)
        #expect(fixture.workspace(meadow)?.sessionChanges.filter == .all)
        #expect(router
            .reviewUnavailableReason(TerminalNotificationTarget(project: meadow, tab: UUID())) == .noAISession)
        fixture.close()
    }

    @Test func canReviewFollowsTheTabsOwnBaseline() async throws {
        let (fixture, _, _, router) = try await routed()
        let workspace = try #require(fixture.workspace(meadow))
        let first = try #require(workspace.terminal.tabs.first)
        let last = try #require(workspace.terminal.tabs.last)
        let target = TerminalNotificationTarget(project: meadow, tab: first.id)
        #expect(router.reviewUnavailableReason(target) == .noAISession)
        last.sessionBaseline = baseline(takenAfter: 0)
        #expect(router.reviewUnavailableReason(target) == .noAISession, "another tab's session is not this one's")
        first.sessionBaseline = .pending
        #expect(router.reviewUnavailableReason(target) == .pending)
        first.sessionBaseline = .failed(.tooLarge)
        #expect(router.reviewUnavailableReason(target) == .tooLarge)
        first.sessionBaseline = baseline(takenAfter: 0)
        #expect(router.reviewUnavailableReason(target) == nil)
        fixture.close()
    }

    @Test func aFolderThatIsNotARepositoryCannotBeReviewed() async throws {
        let fixture = ProjectWindowsFixture(sessions: [FakeTerminalSession()])
        _ = fixture.window([harbor])
        await fixture.startTerminal(harbor)
        let workspace = try #require(fixture.workspace(harbor))
        Task { await workspace.start() } // Ends when the workspace closes.
        #expect(await Poll.until {
            if case .notARepository = workspace.git.state {
                return true
            }
            return false
        })
        let tab = try #require(workspace.terminal.tabs.first)
        let router = TerminalNotificationRouter(
            windows: fixture.windows, workspaces: fixture.workspaces, bringForward: { _ in }, activateApp: {}
        )
        let target = TerminalNotificationTarget(project: harbor, tab: tab.id)
        #expect(router.reviewUnavailableReason(target) == .notARepository)
        fixture.close()
    }
}
