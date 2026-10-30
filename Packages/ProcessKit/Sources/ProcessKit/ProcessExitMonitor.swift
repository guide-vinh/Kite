import CoreKit
import Foundation
import os

/// Bridges `Process.terminationHandler` to async waits with an optional timeout and
/// optional task-cancellation support. Each timed wait owns a timer task that is cancelled as soon as
/// the wait resolves, so short-lived processes do not leave sleeping timers behind.
final class ProcessExitMonitor: Sendable {
    private struct State {
        var status: ProcessExitStatus?
        var waiters: [UUID: CheckedContinuation<ExitWaitOutcome, Never>] = [:]
        /// Waits cancelled before their continuation was registered.
        var cancelledEarly: Set<UUID> = []
        /// Timer tasks of pending timed waits, cancelled once their wait resolves.
        var timers: [UUID: Task<Void, Never>] = [:]
    }

    private let state = OSAllocatedUnfairLock<State>(initialState: State())
    private let timer: any ProcessTimer

    init(timer: any ProcessTimer) {
        self.timer = timer
    }

    var hasExited: Bool {
        state.withLock { $0.status != nil }
    }

    /// Called from the termination handler. Resumes every waiter with `.exited`.
    func recordExit(_ status: ProcessExitStatus) {
        let (waiters, timers) = state.withLock { state in
            state.status = status
            defer {
                state.waiters = [:]
                state.timers = [:]
            }
            return (Array(state.waiters.values), Array(state.timers.values))
        }
        for timer in timers {
            timer.cancel()
        }
        for waiter in waiters {
            waiter.resume(returning: .exited(status))
        }
    }

    /// Waits for the exit. `timeout == nil` waits without limit.
    /// With `honoringCancellation == false` the wait ignores task cancellation (used for the grace period).
    func wait(timeout: Duration?, honoringCancellation: Bool) async -> ExitWaitOutcome {
        let id = UUID()
        guard honoringCancellation else {
            return await suspend(id: id, timeout: timeout)
        }
        return await withTaskCancellationHandler {
            await suspend(id: id, timeout: timeout)
        } onCancel: {
            resolve(id, with: .cancelled, rememberIfPending: true)
        }
    }

    private func suspend(id: UUID, timeout: Duration?) async -> ExitWaitOutcome {
        await withCheckedContinuation { continuation in
            let immediate = state.withLock { state -> ExitWaitOutcome? in
                if let status = state.status {
                    return .exited(status)
                }
                if state.cancelledEarly.remove(id) != nil {
                    return .cancelled
                }
                state.waiters[id] = continuation
                return nil
            }
            if let immediate {
                continuation.resume(returning: immediate)
            } else if let timeout {
                scheduleTimeout(id: id, after: timeout)
            }
        }
    }

    private func scheduleTimeout(id: UUID, after timeout: Duration) {
        let timer = Task.detached { [self] in
            do {
                try await self.timer.sleep(for: timeout)
            } catch {
                // `ProcessTimer.sleep` only throws on cancellation, which means the wait already resolved.
                return
            }
            resolve(id, with: .timedOut, rememberIfPending: false)
        }
        // The wait may have resolved before the timer was stored; then nobody else will cancel it.
        let stillPending = state.withLock { state -> Bool in
            guard state.waiters[id] != nil else { return false }
            state.timers[id] = timer
            return true
        }
        if !stillPending {
            timer.cancel()
        }
    }

    private func resolve(_ id: UUID, with outcome: ExitWaitOutcome, rememberIfPending: Bool) {
        let (waiter, timer) = state.withLock { state in
            let waiter = state.waiters.removeValue(forKey: id)
            let timer = state.timers.removeValue(forKey: id)
            if waiter == nil, rememberIfPending, state.status == nil {
                state.cancelledEarly.insert(id)
            }
            return (waiter, timer)
        }
        timer?.cancel()
        waiter?.resume(returning: outcome)
    }
}
