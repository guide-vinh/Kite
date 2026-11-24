import Foundation

/// Why a check stopped before its end without a verdict of its own (brief LC2-p5 items 4 and 5): the screen locked,
/// or another app became frontmost. The run waits (`LockPausePolicy`, `FocusWaitPolicy`), relaunches the copy fresh
/// and runs the check again from its start, at most `Limits.maxCheckResumes` times.
public enum CheckInterruption: Sendable, Equatable {
    case screenLocked
    case focusLost(String)

    public var summary: String {
        switch self {
        case .screenLocked: "screen locked during the check"
        case let .focusLost(reason): "focus lost during the check (\(reason))"
        }
    }

    /// The NOT RUN reason once the resumes are used up. It keeps the lock / focus prefix (`RunSummary` exit 2).
    public func exhaustedReason(resumes: Int) -> String {
        let prefix = switch self {
        case .screenLocked: SessionLockState.lockedReason
        case .focusLost: FocusRegainPolicy.notFrontmostReason
        }
        return "\(prefix): interrupted again after \(resumes) resumes (\(summary))"
    }

    /// Whether one more resume is allowed after `resumes` were used.
    public static func mayResume(after resumes: Int, limit: Int = Limits.maxCheckResumes) -> Bool {
        resumes < limit
    }
}
