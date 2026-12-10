import os

/// A `CheckedContinuation<Void, Never>` resumed exactly once, by whichever comes first: a change, or the waiting task's
/// cancellation (`KiteTerminalHost.shellEnvironment()`). A resume before the continuation is set resumes it as soon as
/// it is set.
final class ResumeOnceContinuation: Sendable {
    private enum State {
        case waiting
        case set(CheckedContinuation<Void, Never>)
        case resumed
    }

    private let state = OSAllocatedUnfairLock<State>(initialState: .waiting)

    /// Holds `continuation`, or resumes it at once when `resume()` already ran.
    func set(_ continuation: CheckedContinuation<Void, Never>) {
        let resumeNow = state.withLock { state -> Bool in
            guard case .waiting = state else {
                return true
            }
            state = .set(continuation)
            return false
        }
        if resumeNow {
            continuation.resume()
        }
    }

    /// Resumes the continuation the first time; later calls do nothing.
    func resume() {
        let continuation = state.withLock { state -> CheckedContinuation<Void, Never>? in
            defer { state = .resumed }
            if case let .set(continuation) = state {
                return continuation
            }
            return nil
        }
        continuation?.resume()
    }
}
