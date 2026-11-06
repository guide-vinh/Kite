import os

/// A wake-up fired by the event a test waits for (new PTY output, an exit, a finished recording), so the waiter
/// re-checks its condition after each event instead of polling against the wall clock (brief T16, Fix round 1).
///
/// `wait(until:)` never times out by itself: it returns `true` once the condition holds, or `false` when the task is
/// cancelled (by the suite's `.timeLimit(ObservedChange.hangGuard)`, the hang guard). The event's state must be
/// updated before `fire()`, so a change between the waiter's check and its suspension is never missed.
final class EventSignal: Sendable {
    private struct State {
        var generation = 0
        var waiters: [CheckedContinuation<Void, Never>] = []
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    /// Wakes every current waiter; they re-check their conditions.
    func fire() {
        let waiters = state.withLock { state in
            state.generation += 1
            defer { state.waiters = [] }
            return state.waiters
        }
        for waiter in waiters {
            waiter.resume()
        }
    }

    /// Returns `true` once `condition` holds; `false` if the task is cancelled first.
    func wait(until condition: () -> Bool) async -> Bool {
        while !Task.isCancelled {
            let seen = state.withLock { $0.generation }
            if condition() {
                return true
            }
            await withTaskCancellationHandler {
                await suspend(past: seen)
            } onCancel: {
                fire()
            }
        }
        return false
    }

    /// Suspends until the generation moves past `seen`; returns at once when it already has.
    private func suspend(past seen: Int) async {
        await withCheckedContinuation { continuation in
            let resumeNow = state.withLock { state in
                guard state.generation == seen else {
                    return true
                }
                state.waiters.append(continuation)
                return false
            }
            if resumeNow {
                continuation.resume()
            }
        }
    }
}
