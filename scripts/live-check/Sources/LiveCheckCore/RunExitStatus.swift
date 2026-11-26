import Foundation

/// Exit status of `kite-live-check`.
public enum RunExitStatus: Int32, Sendable, Equatable {
    /// No check failed and the run was not aborted.
    case success = 0
    /// At least one check failed.
    case checkFailed = 1
    /// The run was aborted: focus lost too often, a safety refusal, or the copy died.
    case aborted = 2
    /// Setup or usage error (bad arguments, missing app, tool failure before the checks).
    case setupError = 3
    /// The copy's process tree held an internet socket (`NetworkAssert`): the run stopped at once.
    case networkUsed = 4
}
