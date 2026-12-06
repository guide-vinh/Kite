import CoreKit
import Foundation
@testable import Kite
import Testing

/// G3: the sessions board's view model over a fake source, fake routing and a fake clock: the shared snapshot's rows,
/// the visibility count and what it starts, the clock moving only on refresh, open and review handing their targets,
/// and "Next session that needs you" cycling from the last jump or the front window's selected tab.
@MainActor
struct SessionsBoardViewModelTests {
    @MainActor
    private final class Harness {
        let source = FakeMenuBarSessionSource()
        let opened = CallRecorder<TerminalNotificationTarget>()
        let reviewed = CallRecorder<TerminalNotificationTarget>()
        let detectionStarts = CallRecorder<Void>()
        var reasons: [UUID: SessionChangesUnavailableReason] = [:]
        var selected: TerminalNotificationTarget?
        var now = ContinuousClock.now
        var wallNow = Date(timeIntervalSinceReferenceDate: 0)

        func make() -> SessionsBoardViewModel {
            let routing = SessionsBoardRouting(
                open: { [opened] in opened.record($0) },
                review: { [reviewed] in reviewed.record($0) },
                reviewUnavailableReason: { [unowned self] in reasons[$0.tab] },
                selectedTab: { [unowned self] in selected }
            )
            return SessionsBoardViewModel(
                source: source, routing: routing, clock: { [unowned self] in now },
                wallClock: { [unowned self] in wallNow },
                startDetection: { [detectionStarts] in detectionStarts.record(()) },
                tick: RepeatingTick(interval: .seconds(3600))
            )
        }
    }

    private let harbor = URL(filePath: "/Developer/harbor", directoryHint: .isDirectory)

    private func tab(
        _ title: String, _ state: TerminalAgentState, since: ContinuousClock.Instant?, id: UUID = UUID()
    ) -> MenuBarTabFacts {
        MenuBarTabFacts(
            tabID: id, title: title, agent: .claude, agentState: state, bellMarked: false, stateSince: since,
            seenSince: nil
        )
    }

    private func target(_ tab: MenuBarTabFacts) -> TerminalNotificationTarget {
        TerminalNotificationTarget(project: harbor, tab: tab.tabID)
    }

    // MARK: Rows and visibility

    @Test func theRowsAreTheSharedSnapshotsInItsOrder() {
        let harness = Harness()
        let model = harness.make()
        #expect(model.rows.isEmpty)
        let tabs = [tab("idle", .idle, since: nil), tab("waiting", .needsAttention, since: nil)]
        harness.source.menuBarProjects = [MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: tabs)]
        let expected = MenuBarSessionsSnapshot(projects: harness.source.menuBarProjects, moment: model.moment)
        #expect(model.snapshot == expected)
        #expect(model.rows.map(\.name) == ["waiting", "idle"], "needing first")
    }

    @Test func theRowsAreFlatWithEveryWaitingRowFirstWhileTheMenuBarKeepsItsGroups() {
        let harness = Harness()
        let model = harness.make()
        let meadow = URL(filePath: "/Developer/meadow", directoryHint: .isDirectory)
        harness.source.menuBarProjects = [
            MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: [
                tab("alpha", .idle, since: nil), tab("gamma", .needsAttention, since: nil),
            ]),
            MenuBarProjectFacts(url: meadow, name: "meadow", agentTabs: [tab("beta", .needsAttention, since: nil)]),
        ]
        #expect(model.rows.map(\.name) == ["gamma", "beta", "alpha"], "D1: flat, waiting first")
        #expect(model.snapshot.rows.map(\.name) == ["gamma", "alpha", "beta"], "the menu bar's groups unchanged")
    }

    @Test func theVisibilityCountStartsDetectionAndTheTickAndNeverGoesNegative() {
        let harness = Harness()
        let model = harness.make()
        #expect(!model.isVisible)
        #expect(!model.isTicking)
        model.boardDisappeared()
        #expect(model.visibleBoards == 0, "never negative")
        model.boardAppeared()
        #expect(model.isVisible)
        #expect(model.isTicking)
        #expect(harness.detectionStarts.count == 1)
        model.boardAppeared() // A second window.
        #expect(harness.detectionStarts.count == 2, "each appearance asks again (idempotent start)")
        model.boardDisappeared()
        #expect(model.isVisible)
        #expect(model.isTicking, "one board is still on screen")
        model.boardDisappeared()
        #expect(!model.isVisible)
        #expect(!model.isTicking, "nothing ticks with no board on screen")
        model.refresh()
        #expect(harness.detectionStarts.count == 2, "hidden: a refresh starts nothing")
    }

    @Test func theClockMovesOnlyOnRefresh() {
        let harness = Harness()
        let model = harness.make()
        let start = model.now
        harness.now = start + Timing.menuBarSessionsRefresh
        harness.wallNow = harness.wallNow.addingTimeInterval(60)
        #expect(model.now == start, "reading does not move it")
        model.boardAppeared()
        #expect(model.now == harness.now, "appearing refreshes")
        #expect(model.wallNow == harness.wallNow)
        harness.now = harness.now + Timing.menuBarSessionsRefresh
        #expect(model.now != harness.now)
        model.refresh()
        #expect(model.now == harness.now)
    }

    // MARK: Open and review

    @Test func openAndReviewHandTheRowsTarget() throws {
        let harness = Harness()
        let waiting = tab("fix", .needsAttention, since: nil)
        harness.source.menuBarProjects = [MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: [waiting])]
        let model = harness.make()
        let row = try #require(model.rows.first)
        model.open(row)
        model.review(row)
        #expect(harness.opened.values == [target(waiting)])
        #expect(harness.reviewed.values == [target(waiting)])
        #expect(model.canReview(row))
        harness.reasons[waiting.tabID] = .pending
        #expect(!model.canReview(row))
        #expect(model.reviewUnavailableReason(row) == .pending)
    }

    // MARK: Next session that needs you

    @Test func nextCyclesOldestFirstFromTheLastJump() {
        let harness = Harness()
        let start = harness.now
        let early = tab("early", .needsAttention, since: start)
        let late = tab("late", .needsAttention, since: start + .seconds(60))
        let working = tab("working", .working(progress: nil), since: start)
        harness.source.menuBarProjects = [
            MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: [late, working, early]),
        ]
        let model = harness.make()
        #expect(model.hasSessionNeedingYou)
        #expect(model.nextNeedingYou())
        #expect(model.nextNeedingYou())
        #expect(model.nextNeedingYou(), "wraps")
        #expect(harness.opened.values == [target(early), target(late), target(early)])
    }

    @Test func nextStartsAfterTheFrontWindowsSelectedTab() {
        let harness = Harness()
        let start = harness.now
        let early = tab("early", .needsAttention, since: start)
        let late = tab("late", .needsAttention, since: start + .seconds(60))
        harness.source.menuBarProjects = [MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: [early, late])]
        harness.selected = target(early)
        let model = harness.make()
        model.nextNeedingYou()
        #expect(harness.opened.values == [target(late)])
    }

    @Test func whenTheJumpedRowStopsWaitingOrClosesTheSelectedTabDecides() {
        let harness = Harness()
        let start = harness.now
        let first = tab("first", .needsAttention, since: start)
        let second = tab("second", .needsAttention, since: start + .seconds(60))
        let third = tab("third", .needsAttention, since: start + .seconds(120))
        harness.source.menuBarProjects = [
            MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: [first, second, third]),
        ]
        let model = harness.make()
        model.nextNeedingYou() // first
        // `first` stops waiting; the user is on `second`.
        let answered = tab("first", .idle, since: start, id: first.tabID)
        harness.source.menuBarProjects = [
            MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: [answered, second, third]),
        ]
        harness.selected = target(second)
        model.nextNeedingYou()
        #expect(harness.opened.values.last == target(third))
        // `third` closes; nothing selected: the first waiting row.
        harness.source.menuBarProjects = [MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: [second])]
        harness.selected = nil
        model.nextNeedingYou()
        #expect(harness.opened.values.last == target(second))
    }

    @Test func oneWaitingRowStaysOnItAndNoneDoesNotJump() {
        let harness = Harness()
        let only = tab("only", .needsAttention, since: nil)
        harness.source.menuBarProjects = [MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: [only])]
        let model = harness.make()
        model.nextNeedingYou()
        model.nextNeedingYou()
        #expect(harness.opened.values == [target(only), target(only)])
        let answered = tab("only", .idle, since: nil, id: only.tabID)
        harness.source.menuBarProjects = [MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: [answered])]
        #expect(!model.hasSessionNeedingYou)
        #expect(!model.nextNeedingYou())
        #expect(harness.opened.count == 2, "no jump")
    }
}
