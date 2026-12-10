import Foundation

/// One moment on both clocks the menu bar meets (step 52): Kite's own stamps are `ContinuousClock` instants, the AI
/// tool's files carry wall-clock dates. Read together, so a date converts to an instant on the same timeline.
struct MenuBarMoment: Sendable, Equatable {
    let instant: ContinuousClock.Instant
    let date: Date

    /// The instant `date` was, measured back (or forward) from this moment.
    func instant(of other: Date) -> ContinuousClock.Instant {
        instant + .seconds(date.distance(to: other))
    }
}
