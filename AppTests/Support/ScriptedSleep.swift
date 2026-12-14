import os

/// A `RepeatingTick` sleep the test ends by hand: each call waits until `release()` returns it, or throws
/// `CancellationError` when its task is cancelled first. `waitForCalls(_:)` lets a test wait until the loop sleeps.
final class ScriptedSleep: Sendable {
    private struct State {
        var calls = 0
        var pending: CheckedContinuation<Void, any Error>?
        var callWaiters: [(count: Int, continuation: CheckedContinuation<Void, Never>)] = []
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    /// The sleep to pass to `RepeatingTick(interval:sleep:)`.
    func sleep(_: Duration) async throws {
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                let ready = state.withLock { state in
                    state.calls += 1
                    state.pending = continuation
                    let ready = state.callWaiters.filter { $0.count <= state.calls }
                    state.callWaiters.removeAll { $0.count <= state.calls }
                    return ready.map(\.continuation)
                }
                ready.forEach { $0.resume() }
                if Task.isCancelled {
                    takePending()?.resume(throwing: CancellationError())
                }
            }
        } onCancel: {
            takePending()?.resume(throwing: CancellationError())
        }
    }

    /// Returns the sleep that is waiting now, as if its interval had passed.
    func release() {
        takePending()?.resume()
    }

    /// Returns once `sleep` has been called `count` times in all.
    func waitForCalls(_ count: Int) async {
        await withCheckedContinuation { continuation in
            let reached = state.withLock { state in
                if state.calls >= count {
                    return true
                }
                state.callWaiters.append((count, continuation))
                return false
            }
            if reached {
                continuation.resume()
            }
        }
    }

    private func takePending() -> CheckedContinuation<Void, any Error>? {
        state.withLock { state in
            let pending = state.pending
            state.pending = nil
            return pending
        }
    }
}
