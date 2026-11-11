import Foundation

/// What `FocusGuard` allows before one input event.
public enum FocusDecision: Sendable, Equatable {
    /// The copy is frontmost: the event may be sent.
    case proceed
    /// Focus is elsewhere: stop this check (fail "focus lost"), never retry blindly.
    case failCheck(String)
    /// Focus was lost too often: stop the whole run.
    case abortRun(String)
}
