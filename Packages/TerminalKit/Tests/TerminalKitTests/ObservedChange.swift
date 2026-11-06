import Observation
import os
import Testing

/// Waits on the main actor for a condition over `@Observable` state to hold, woken by the state change itself
/// (Observation) instead of polling against a wall-clock deadline (brief T18, Fix round 4).
///
/// A polling wait on the main actor measures its deadline in wall time, but it can only look at the condition when
/// the main actor runs it. When the main actor has a long queue of other tests' work (debug build, parallel suites,
/// a loaded machine), the event the wait is for (e.g. the session's spawn completion, which hops to the main actor)
/// is already queued behind that work, and the waiter's next look comes after the deadline but before the queued
/// event: the wait fails although nothing is wrong. This wait has no deadline: it returns when the condition holds,
/// or `false` when the test is cancelled (by a suite's `.timeLimit`, the hang guard).
@MainActor
enum ObservedChange {
    /// The hang guard for suites that wait with `wait(until:)` (Swift Testing's `.timeLimit`, whole minutes): it ends
    /// a test whose event never comes. It is no budget for the event: a slow machine delays, but never fails, a wait.
    nonisolated static let hangGuard: TimeLimitTrait.Duration = .minutes(1)

    /// Returns `true` once `condition` holds; `false` if the task is cancelled first. `condition` must read the
    /// `@Observable` properties it depends on, so that every change of them wakes the wait.
    static func wait(until condition: () -> Bool) async -> Bool {
        while !Task.isCancelled {
            let signal = Signal()
            let holds = withObservationTracking(condition, onChange: { signal.fire() })
            if holds {
                return true
            }
            await withTaskCancellationHandler {
                await signal.wait()
            } onCancel: {
                signal.fire()
            }
        }
        return false
    }

    /// A one-shot wake-up: `fire()` before or after `wait()` resumes it exactly once.
    private final class Signal: Sendable {
        private enum Phase {
            case pending
            case waiting(CheckedContinuation<Void, Never>)
            case fired
        }

        private let phase = OSAllocatedUnfairLock(initialState: Phase.pending)

        func wait() async {
            await withCheckedContinuation { continuation in
                let resumeNow = phase.withLock { phase in
                    guard case .pending = phase else {
                        return true
                    }
                    phase = .waiting(continuation)
                    return false
                }
                if resumeNow {
                    continuation.resume()
                }
            }
        }

        func fire() {
            let waiting: CheckedContinuation<Void, Never>? = phase.withLock { phase in
                defer { phase = .fired }
                guard case let .waiting(continuation) = phase else {
                    return nil
                }
                return continuation
            }
            waiting?.resume()
        }
    }
}
