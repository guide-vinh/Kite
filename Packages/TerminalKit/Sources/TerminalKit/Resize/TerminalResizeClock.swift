/// Where a `TerminalResizeThrottle` reads the time and how it schedules its trailing send. The app uses `live`
/// (the continuous clock, one `Task` per trailing send); tests pass a clock they move by hand, so a resize burst
/// needs no wall-clock sleeps on the main actor.
struct TerminalResizeClock: Sendable {
    let now: @MainActor @Sendable () -> ContinuousClock.Instant
    let schedule: TerminalResizeThrottle.Scheduler

    static let live = TerminalResizeClock(
        now: { ContinuousClock.now },
        schedule: TerminalResizeThrottle.taskScheduler
    )
}
