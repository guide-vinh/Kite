import Foundation

/// What `FocusRegainPolicy` decides before a check (or after one re-activation of the copy).
public enum FocusRegainDecision: Sendable, Equatable {
    /// The copy is frontmost: run the check.
    case proceed
    /// The copy is not frontmost: activate it once (attempt `attempt` of `limit`), wait, then ask
    /// `FocusRegainPolicy.afterReactivation`.
    case reactivate(attempt: Int, limit: Int)
    /// The copy is not frontmost and will not be made frontmost: the check is `notRun(reason)`; a loss was counted.
    case notRun(String)
    /// Focus was lost too often: stop the whole run.
    case abortRun(String)
}
