import Foundation

/// Brief LC2-p5 item 5: when another app is frontmost, the harness waits for the copy to be frontmost again (poll
/// `Timing.focusWaitPoll`, at most `Timing.focusWaitLimit`) and never activates anything but the copy. A locked
/// screen ends the wait as `.locked` (the lock pause takes over). Giving up makes the check NOT RUN, not FAIL.
public struct FocusWaitPolicy: Sendable, Equatable {
    public enum Decision: Sendable, Equatable {
        case proceed
        case wait
        case locked
        case giveUp(String)
    }

    public let poll: Duration
    public let limit: Duration

    public init(poll: Duration = Timing.focusWaitPoll, limit: Duration = Timing.focusWaitLimit) {
        self.poll = poll
        self.limit = limit
    }

    /// Starts with `FocusRegainPolicy.notFrontmostReason`, so the NOT RUN line makes the run exit 2 (`RunSummary`).
    public func giveUpReason(frontmostBundleID: String?) -> String {
        "\(FocusRegainPolicy.notFrontmostReason) for \(limit) of waiting (frontmost: \(frontmostBundleID ?? "none"))"
    }

    public func decide(
        frontmostBundleID: String?,
        copyBundleID: String,
        sessionUsable: Bool,
        elapsed: Duration
    ) -> Decision {
        if !sessionUsable {
            return .locked
        }
        if frontmostBundleID == copyBundleID {
            return .proceed
        }
        return elapsed >= limit ? .giveUp(giveUpReason(frontmostBundleID: frontmostBundleID)) : .wait
    }
}
