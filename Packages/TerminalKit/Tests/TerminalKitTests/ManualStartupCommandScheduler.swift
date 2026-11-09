@testable import TerminalKit

/// A clock the test moves by hand: timers run in deadline order during `advance(by:)`, so the gate's timing is tested
/// without real time.
@MainActor
final class ManualStartupCommandScheduler {
    private struct Timer {
        let deadline: Duration
        let action: @MainActor @Sendable () -> Void
    }

    private var now: Duration = .zero
    private var timers: [Timer] = []

    /// The delays asked for, in order.
    private(set) var requestedDelays: [Duration] = []

    var scheduler: TerminalStartupCommandGate.Scheduler {
        { delay, action in
            self.requestedDelays.append(delay)
            self.timers.append(Timer(deadline: self.now + delay, action: action))
        }
    }

    func advance(by interval: Duration) {
        let target = now + interval
        while let next = timers.filter({ $0.deadline <= target }).min(by: { $0.deadline < $1.deadline }) {
            timers.removeAll { $0.deadline == next.deadline }
            now = next.deadline
            next.action()
        }
        now = target
    }
}
