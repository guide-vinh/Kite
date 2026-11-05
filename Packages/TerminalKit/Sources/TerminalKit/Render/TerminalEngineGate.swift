import Dispatch
import os

/// Lets the view take the engine lock ahead of a feeding thread (brief T17 round B2; ADR 0031 D10: the main thread
/// never stalls > 50 ms). The engine lock (`os_unfair_lock`) is not fair: a reader thread feeding chunk after chunk
/// takes it again before a woken waiter runs, so during a mixed `cat` the main thread waited 20–50 ms for one frame.
///
/// A caller that must not wait behind output (every engine call but `feed`) runs inside `prioritized(_:)`; a feeder
/// calls `yieldToPrioritizedCallers()` before it takes the lock and so pauses between two chunks until no
/// prioritized caller is waiting or inside. A feeder never waits for longer than those callers hold the lock.
final class TerminalEngineGate: Sendable {
    private struct State {
        /// Prioritized callers waiting for the engine lock or holding it.
        var prioritized = 0
        /// Feeders paused until `prioritized` is back to zero, each signalled once.
        var pausedFeeders: [DispatchSemaphore] = []
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    /// Runs `body` (which takes the engine lock) with feeders held back.
    func prioritized<Result>(_ body: () -> Result) -> Result {
        state.withLock { $0.prioritized += 1 }
        defer {
            let released: [DispatchSemaphore] = state.withLock { state in
                state.prioritized -= 1
                guard state.prioritized == 0 else {
                    return []
                }
                defer { state.pausedFeeders.removeAll() }
                return state.pausedFeeders
            }
            for feeder in released {
                feeder.signal()
            }
        }
        return body()
    }

    /// Returns at once when no prioritized caller is waiting; otherwise when the last of them is done.
    func yieldToPrioritizedCallers() {
        let pause: DispatchSemaphore? = state.withLock { state in
            guard state.prioritized > 0 else {
                return nil
            }
            let semaphore = DispatchSemaphore(value: 0)
            state.pausedFeeders.append(semaphore)
            return semaphore
        }
        pause?.wait()
    }
}
