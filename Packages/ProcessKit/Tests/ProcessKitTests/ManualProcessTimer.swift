import Foundation
import os
import ProcessKit

/// A `ProcessTimer` the test fires itself: every `sleep(for:)` is recorded as a request and waits until `fire(_:)`
/// (time passed) or until its task is cancelled (the runner's wait resolved first: it throws `CancellationError`, as
/// `Task.sleep` does). Waiting for a request is event-driven (`waitForRequest(_:)`), with no deadline.
final class ManualProcessTimer: ProcessTimer {
    enum Outcome: Equatable {
        case pending
        case fired
        case cancelled
    }

    struct Request: Equatable {
        let duration: Duration
        var outcome: Outcome
    }

    private struct State {
        var requests: [Request] = []
        var sleepers: [Int: CheckedContinuation<Void, Never>] = [:]
        var requestWaiters: [(count: Int, continuation: CheckedContinuation<Void, Never>)] = []
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    /// Every request so far, in order.
    var requests: [Request] {
        state.withLock { $0.requests }
    }

    func sleep(for duration: Duration) async throws {
        let index = state.withLock { state -> Int in
            state.requests.append(Request(duration: duration, outcome: .pending))
            return state.requests.count - 1
        }
        resumeRequestWaiters()
        await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                let alreadyDone = state.withLock { state -> Bool in
                    guard state.requests[index].outcome == .pending else { return true }
                    state.sleepers[index] = continuation
                    return false
                }
                if alreadyDone {
                    continuation.resume()
                }
            }
        } onCancel: {
            finish(index, as: .cancelled)
        }
        if requests[index].outcome == .cancelled {
            throw CancellationError()
        }
    }

    /// Ends request `index` as if its duration had passed.
    func fire(_ index: Int) {
        finish(index, as: .fired)
    }

    /// Returns once at least `count` sleeps were requested.
    func waitForRequest(_ count: Int) async {
        await withCheckedContinuation { continuation in
            let ready = state.withLock { state -> Bool in
                guard state.requests.count < count else { return true }
                state.requestWaiters.append((count, continuation))
                return false
            }
            if ready {
                continuation.resume()
            }
        }
    }

    private func finish(_ index: Int, as outcome: Outcome) {
        let sleeper = state.withLock { state -> CheckedContinuation<Void, Never>? in
            guard index < state.requests.count, state.requests[index].outcome == .pending else { return nil }
            state.requests[index].outcome = outcome
            return state.sleepers.removeValue(forKey: index)
        }
        sleeper?.resume()
    }

    private func resumeRequestWaiters() {
        let ready = state.withLock { state -> [CheckedContinuation<Void, Never>] in
            let count = state.requests.count
            let ready = state.requestWaiters.filter { $0.count <= count }.map(\.continuation)
            state.requestWaiters.removeAll { $0.count <= count }
            return ready
        }
        for continuation in ready {
            continuation.resume()
        }
    }
}
