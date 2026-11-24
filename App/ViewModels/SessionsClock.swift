import Foundation
import Observation

/// The clock the AI session rows are measured to (steps 51, 52, G3): `now` and `wallNow` are stored and move only on
/// `advance()`, so a view that shows the rows' times redraws on its own tick, not on every read. Shared by the menu
/// bar's view model and the sessions board's, each with its own instance (one can be open while the other is not).
@MainActor
@Observable
final class SessionsClock {
    /// The time the rows' durations are measured to.
    private(set) var now: ContinuousClock.Instant
    /// The wall-clock date read with `now`: the AI tool's file dates convert through it (`MenuBarMoment`).
    private(set) var wallNow: Date

    @ObservationIgnored private let clock: @MainActor () -> ContinuousClock.Instant
    @ObservationIgnored private let wallClock: @MainActor () -> Date

    init(
        clock: @escaping @MainActor () -> ContinuousClock.Instant,
        wallClock: @escaping @MainActor () -> Date
    ) {
        self.clock = clock
        self.wallClock = wallClock
        now = clock()
        wallNow = wallClock()
    }

    /// `now` and `wallNow` together.
    var moment: MenuBarMoment {
        MenuBarMoment(instant: now, date: wallNow)
    }

    /// The clocks' time now, without moving `now` (a command that acts at once, with nothing on screen to redraw).
    var currentMoment: MenuBarMoment {
        MenuBarMoment(instant: clock(), date: wallClock())
    }

    /// Moves `now` and `wallNow` to the clocks' time.
    func advance() {
        now = clock()
        wallNow = wallClock()
    }
}
