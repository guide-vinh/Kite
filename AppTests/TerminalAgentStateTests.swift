import CoreKit
import Foundation
@testable import Kite
import Testing

/// Step 50 A3 and W4 through the terminal panel (fake sessions, fake clock and timer): each trigger in view, not in
/// view and with Kite inactive; what clears "needs you"; working and its stale end; the long-command threshold with
/// shell integration on and off; the rate limit and folding; the Dock badge.
@MainActor
struct TerminalAgentStateTests {
    private static let message = TerminalAgentSignal.attention(TerminalAgentMessage(title: nil, body: "Approve?"))

    // MARK: Triggers

    @Test func aTriggerInTheTabInViewDoesNothing() async {
        let fixture = await TerminalAttentionFixture(count: 2)
        fixture.sessions[0].simulateBell()
        fixture.sessions[0].simulateAgentSignal(Self.message)
        #expect(fixture.state(0) == .idle)
        #expect(await fixture.posted().isEmpty)
    }

    @Test func eachTriggerInAnotherTabNeedsYouAndNotifies() async throws {
        let fixture = await TerminalAttentionFixture(count: 2)
        fixture.sessions[1].simulateAgentSignal(Self.message)
        #expect(fixture.state(1) == .needsAttention)
        let posted = await fixture.posted()
        try #require(posted.count == 1)
        #expect(posted[0].body == "Approve?")
        #expect(posted[0].title == "kite — tab")
        #expect(TerminalNotificationTarget(userInfo: posted[0].userInfo)
            == TerminalNotificationTarget(project: fixture.terminal.projectRoot, tab: fixture.terminal.tabs[1].id))

        fixture.timer.advance(.seconds(11))
        fixture.sessions[1].simulateBell()
        #expect(await fixture.posted().last?.body == "Bell")
    }

    @Test func aTriggerInTheTabInViewWhileKiteIsInactiveNotifies() async {
        let fixture = await TerminalAttentionFixture(count: 1)
        fixture.center.setAppActive(false)
        fixture.sessions[0].simulateBell()
        #expect(fixture.state(0) == .needsAttention)
        #expect(await fixture.posted().count == 1)
        fixture.center.setAppActive(true)
        #expect(fixture.state(0) == .idle, "seen once Kite is active")
        #expect(fixture.poster.removed.contains(TerminalNotificationTarget.identifier(of: fixture.terminal.tabs[0].id)))
    }

    @Test func aHiddenPanelOrAnotherProjectCountsAsNotInView() async {
        let fixture = await TerminalAttentionFixture(count: 1)
        fixture.terminal.setPanelShown(false)
        fixture.sessions[0].simulateBell()
        #expect(fixture.state(0) == .needsAttention)
        fixture.terminal.setPanelShown(true)
        #expect(fixture.state(0) == .idle)
        fixture.terminal.setWindowOnScreen(false)
        fixture.sessions[0].simulateAgentSignal(Self.message)
        #expect(fixture.state(0) == .needsAttention)
    }

    @Test func typingClearsNeedsYou() async {
        let fixture = await TerminalAttentionFixture(count: 2)
        fixture.sessions[1].simulateBell()
        fixture.sessions[1].simulateUserInput()
        #expect(fixture.state(1) == .idle)
    }

    @Test func selectingTheTabClearsNeedsYouAndRemovesItsNotification() async {
        let fixture = await TerminalAttentionFixture(count: 2)
        fixture.sessions[1].simulateBell()
        let tab = fixture.terminal.tabs[1].id
        fixture.terminal.select(id: tab)
        #expect(fixture.state(1) == .idle)
        #expect(fixture.poster.removed.contains(TerminalNotificationTarget.identifier(of: tab)))
    }

    @Test func theSettingOffKeepsTheStateButPostsNothing() async {
        let fixture = await TerminalAttentionFixture(count: 2, enabled: false)
        fixture.sessions[1].simulateBell()
        #expect(fixture.state(1) == .needsAttention)
        #expect(await fixture.posted().isEmpty)
        fixture.center.setAppActive(false)
        #expect(fixture.badge.shown == 0)
    }

    @Test(arguments: [LocalNotificationAuthorization.denied, .notDetermined])
    func withoutPermissionNothingIsPosted(status: LocalNotificationAuthorization) async {
        let fixture = await TerminalAttentionFixture(count: 2, status: status)
        fixture.sessions[1].simulateBell()
        #expect(await fixture.posted().isEmpty)
        #expect(fixture.poster.requestCount == 0, "a trigger never asks for permission")
    }

    // MARK: Working

    @Test func progressMakesWorkingAndRemoveOrTheEndClearsIt() async {
        let fixture = await TerminalAttentionFixture(count: 1)
        let session = fixture.sessions[0]
        session.simulateAgentSignal(.progress(.set(percent: 25)))
        #expect(fixture.state(0) == .working(progress: 25))
        session.simulateAgentSignal(.progress(.remove))
        #expect(fixture.state(0) == .idle)
        session.simulateAgentSignal(.progress(.indeterminate))
        session.simulateShellCommand(ShellCommand(text: "claude", startedAt: .now, finishedAt: .now, exitStatus: 0))
        #expect(fixture.state(0) == .idle, "the agent's command ended")
        session.simulateAgentSignal(.progress(.indeterminate))
        session.simulateExit(.exited(0))
        #expect(fixture.state(0) == .idle, "the shell ended")
    }

    @Test func workingEndsAfterTheStaleIntervalWithoutOutput() async {
        let fixture = await TerminalAttentionFixture(count: 1)
        let session = fixture.sessions[0]
        session.simulateAgentSignal(.progress(.indeterminate))
        fixture.timer.advance(.seconds(20))
        session.simulateAgentSignal(.output)
        fixture.timer.advance(.seconds(15))
        #expect(fixture.state(0) == .working(progress: nil), "output at 20 s: the deadline is 50 s")
        fixture.timer.advance(.seconds(15))
        #expect(fixture.state(0) == .idle)
        #expect(fixture.timer.pendingCount == 0)
    }

    @Test func needsYouWinsOverWorkingUntilSeen() async {
        let fixture = await TerminalAttentionFixture(count: 2)
        fixture.sessions[1].simulateAgentSignal(.progress(.set(percent: 50)))
        fixture.sessions[1].simulateAgentSignal(Self.message)
        #expect(fixture.state(1) == .needsAttention)
        fixture.terminal.select(id: fixture.terminal.tabs[1].id)
        #expect(fixture.state(1) == .working(progress: 50))
    }

    // MARK: Long commands

    private static func command(seconds: TimeInterval, exit: Int32? = 1) -> ShellCommand {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        return ShellCommand(text: "make", startedAt: start, finishedAt: start + seconds, exitStatus: exit)
    }

    @Test func aLongCommandInAnotherTabNotifiesWithItsExitAndDuration() async {
        let fixture = await TerminalAttentionFixture(count: 2)
        fixture.store.set(60, for: AppSettings.terminalLongCommandSeconds)
        fixture.sessions[1].simulateShellCommand(Self.command(seconds: 59))
        #expect(fixture.state(1) == .idle, "under the threshold")
        fixture.sessions[1].simulateShellCommand(Self.command(seconds: 61))
        #expect(fixture.state(1) == .needsAttention)
        let posted = await fixture.posted()
        #expect(posted.map(\.body) == ["Command finished (exit 1) after 61 s"])
        #expect(!posted[0].body.contains("make"), "no command text")
    }

    @Test func aCommandStillRunningWhenTheShellEndedDoesNotNotify() async {
        let fixture = await TerminalAttentionFixture(count: 2)
        let start = Date(timeIntervalSinceReferenceDate: 0)
        fixture.sessions[1].simulateShellCommand(ShellCommand(
            text: "x",
            startedAt: start,
            finishedAt: nil,
            exitStatus: nil
        ))
        #expect(fixture.state(1) == .idle)
    }

    /// Without shell integration a session reports no command, so nothing notifies; with it, the default 30 s apply.
    @Test(arguments: [false, true])
    func theLongCommandTriggerFollowsShellIntegration(integrated: Bool) async {
        let fixture = await TerminalAttentionFixture(count: 2)
        if integrated {
            fixture.sessions[1].simulateShellCommand(Self.command(seconds: 30))
        }
        #expect(fixture.state(1) == (integrated ? .needsAttention : .idle))
    }

    // MARK: Rate limit, badge

    @Test func triggersInsideTheIntervalFoldIntoOneLaterNotification() async {
        let fixture = await TerminalAttentionFixture(count: 2)
        fixture.sessions[1].simulateBell()
        fixture.timer.advance(.seconds(2))
        fixture.sessions[1].simulateBell()
        fixture.sessions[1].simulateAgentSignal(Self.message)
        #expect(await fixture.posted().count == 1)
        fixture.timer.advance(.seconds(8))
        let posted = await fixture.posted()
        #expect(posted.map(\.body) == ["Bell", "Approve?"], "the latest of the folded ones, once")
        #expect(Set(posted.map(\.identifier)).count == 1, "one tab, one notification identifier")
    }

    @Test func aTabSeenBeforeTheFlushDropsTheFoldedOne() async {
        let fixture = await TerminalAttentionFixture(count: 2)
        fixture.sessions[1].simulateBell()
        fixture.sessions[1].simulateBell()
        fixture.terminal.select(id: fixture.terminal.tabs[1].id)
        fixture.timer.advance(.seconds(10))
        #expect(await fixture.posted().count == 1)
    }

    @Test func theDockBadgeCountsTabsNeedingYouWhileKiteIsInactive() async {
        let fixture = await TerminalAttentionFixture(count: 3)
        fixture.center.setAppActive(false)
        fixture.sessions[1].simulateBell()
        fixture.sessions[2].simulateBell()
        fixture.sessions[2].simulateBell()
        #expect(fixture.badge.shown == 2)
        fixture.sessions[2].simulateUserInput()
        #expect(fixture.badge.shown == 1)
        fixture.center.setAppActive(true)
        #expect(fixture.badge.shown == 0, "shown only while inactive")
        fixture.center.setAppActive(false)
        #expect(fixture.badge.shown == 1, "the tab not seen yet")
        fixture.terminal.closeTab(id: fixture.terminal.tabs[1].id)
        #expect(fixture.badge.shown == 0)
    }
}
