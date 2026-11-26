@testable import TerminalKit

/// A clock the test moves by hand for `TerminalResizeThrottle`: `now` starts at a fixed instant, and timers run in
/// deadline order during `advance(by:)`, each seeing its own deadline as `now`.
@MainActor
final class ManualResizeClock {
    private struct Timer {
        let deadline: Duration
        let action: @MainActor @Sendable () -> Void
    }

    private let origin = ContinuousClock.now
    private(set) var elapsed: Duration = .zero
    private var timers: [Timer] = []

    var now: ContinuousClock.Instant {
        origin + elapsed
    }

    /// What the throttle reads and schedules on: this clock.
    var resizeClock: TerminalResizeClock {
        TerminalResizeClock(
            now: { self.now },
            schedule: { delay, action in
                self.timers.append(Timer(deadline: self.elapsed + delay, action: action))
            }
        )
    }

    func advance(by interval: Duration) {
        let target = elapsed + interval
        while let index = timers.indices.filter({ timers[$0].deadline <= target })
            .min(by: { timers[$0].deadline < timers[$1].deadline })
        {
            let timer = timers.remove(at: index)
            elapsed = timer.deadline
            timer.action()
        }
        elapsed = target
    }
}
