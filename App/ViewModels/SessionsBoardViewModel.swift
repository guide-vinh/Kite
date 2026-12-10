import Foundation
import Observation

/// The sessions board (G3): every agent tab of every open project, and "Next session that needs you". One instance
/// app-wide, owned by the composition root; the board can be visible in several windows at once.
///
/// **Shared model:** the rows are the menu bar's (`MenuBarSessionsSnapshot` over the same `MenuBarSessionSource`), but
/// flat (`SessionsBoardOrder`, D1): every row that needs the user first, then the rest, each part in the menu bar's
/// order. They follow the source by observation, as the menu bar's do; only the clock is stored (`SessionsClock`), and
/// it moves on `refresh()`: when a board appears and on the `Timing.menuBarSessionsRefresh` tick while one is visible
/// (the rows' times count whole minutes, as the menu bar's do). Nothing ticks while no board is visible.
///
/// **Detection** needs the rail poller: `startDetection` (its idempotent `start()`) runs on each `refresh()` while a
/// board is visible. The composition root also wants the agent tabs' facts while `isVisible`.
@MainActor
@Observable
final class SessionsBoardViewModel {
    /// How many boards are on screen now.
    private(set) var visibleBoards = 0

    @ObservationIgnored private let time: SessionsClock
    @ObservationIgnored private let source: any MenuBarSessionSource
    @ObservationIgnored private let routing: SessionsBoardRouting
    @ObservationIgnored private let startDetection: @MainActor () -> Void
    @ObservationIgnored private let tick: RepeatingTick
    /// The tab "Next session that needs you" jumped to last.
    @ObservationIgnored private var lastJumped: TerminalNotificationTarget?

    /// - Parameters:
    ///   - startDetection: starts the rail poller (`ProjectRailViewModel.startPolling()`, idempotent).
    ///   - tick: the clock's tick while a board is visible.
    init(
        source: any MenuBarSessionSource,
        routing: SessionsBoardRouting,
        clock: @escaping @MainActor () -> ContinuousClock.Instant = { ContinuousClock.now },
        wallClock: @escaping @MainActor () -> Date = { Date() },
        startDetection: @escaping @MainActor () -> Void,
        tick: RepeatingTick = RepeatingTick(interval: Timing.menuBarSessionsRefresh)
    ) {
        self.source = source
        self.routing = routing
        self.startDetection = startDetection
        self.tick = tick
        time = SessionsClock(clock: clock, wallClock: wallClock)
    }

    // MARK: Rows

    var snapshot: MenuBarSessionsSnapshot {
        MenuBarSessionsSnapshot(projects: source.menuBarProjects, moment: time.moment)
    }

    /// The board's rows: every waiting row first, then the rest (`SessionsBoardOrder`); the menu bar keeps its groups.
    var rows: [MenuBarSessionRow] {
        SessionsBoardOrder.rows(snapshot.rows)
    }

    /// The time the rows' durations are measured to.
    var now: ContinuousClock.Instant {
        time.now
    }

    /// The wall-clock date read with `now`.
    var wallNow: Date {
        time.wallNow
    }

    /// `now` and `wallNow` together.
    var moment: MenuBarMoment {
        time.moment
    }

    // MARK: Visibility

    var isVisible: Bool {
        visibleBoards > 0
    }

    /// Whether the clock ticks (a board is visible).
    var isTicking: Bool {
        tick.isRunning
    }

    /// A board came on screen: the clock moves, detection starts, and the first one starts the tick.
    func boardAppeared() {
        visibleBoards += 1
        refresh()
        if visibleBoards == 1 {
            tick.start { [weak self] in
                self?.refresh()
            }
        }
    }

    /// A board left the screen; the last one stops the tick. Never below zero.
    func boardDisappeared() {
        guard visibleBoards > 0 else {
            return
        }
        visibleBoards -= 1
        if visibleBoards == 0 {
            tick.stop()
        }
    }

    /// Moves the clock and, while a board is visible, makes sure detection runs.
    func refresh() {
        time.advance()
        if isVisible {
            startDetection()
        }
    }

    // MARK: Actions

    /// A click or ↩ on `row`: Kite forward on its tab, focused.
    func open(_ row: MenuBarSessionRow) {
        routing.open(row.target)
    }

    /// Review on `row`: its project's window forward with the project active and the tab selected, then the Changes
    /// tool window on "This session" for it. Does nothing more than `open`'s fronting when it cannot be reviewed.
    func review(_ row: MenuBarSessionRow) {
        routing.review(row.target)
    }

    func canReview(_ row: MenuBarSessionRow) -> Bool {
        reviewUnavailableReason(row) == nil
    }

    /// Why `row` cannot be reviewed (step B shows `text()`); `nil` when it can.
    func reviewUnavailableReason(_ row: MenuBarSessionRow) -> SessionChangesUnavailableReason? {
        routing.reviewUnavailableReason(row.target)
    }

    // MARK: Next session that needs you

    /// Whether "Next session that needs you" has somewhere to go (its enabled state).
    var hasSessionNeedingYou: Bool {
        !needsYouOrder.isEmpty
    }

    /// Jumps to the waiting session after the current one (`SessionsNeedsYouOrder`), focused. The current one is the
    /// tab this command jumped to last while it still waits, else the front window's selected tab. Returns whether it
    /// jumped (`false`: nothing waits).
    @discardableResult
    func nextNeedingYou() -> Bool {
        let order = needsYouOrder
        let current = lastJumped.flatMap { order.contains($0) ? $0 : nil } ?? routing.selectedTab()
        guard let row = order.next(after: current) else {
            return false
        }
        routing.open(row.target)
        lastJumped = row.target
        return true
    }

    /// Read at the clocks' time now: the command acts at once, whether or not a board shows the rows.
    private var needsYouOrder: SessionsNeedsYouOrder {
        SessionsNeedsYouOrder(rows: MenuBarSessionsSnapshot(
            projects: source.menuBarProjects, moment: time.currentMoment
        ).rows)
    }
}
