import Foundation

/// HARNESSSTUCK (ADR 2026-12-11-hosted-focus-loss-costs-one-row): what the run does when the copy loses the front.
/// - Without a `HostedRunner` (a person's Mac): as before. The harness waits for the copy (`FocusWaitPolicy`, never
///   activating it), resumes a check at most `Limits.maxCheckResumes` times, and the `Limits.maxFocusLosses`-th loss
///   aborts the run.
/// - With one (the GitHub-hosted runner, nobody at the screen): after a loss the copy is re-activated
///   (`FocusRegainer.reactivateHosted`) and the row runs again once (`Limits.hostedRowRetries`); a copy that still is
///   not frontmost makes that row NOT RUN with the reason, and the next rows go on. Waits are short
///   (`Timing.hostedFocusWaitLimit`), since nobody will bring the copy back, and losses never abort the run.
public struct FocusRecoveryPolicy: Sendable, Equatable {
    public enum Decision: Sendable, Equatable {
        /// The copy is frontmost again: relaunch it fresh and run the row again.
        case retry
        /// It is not: the row is NOT RUN with this reason; the run goes on.
        case notRun(String)
    }

    public let hosted: HostedRunner?

    public init(hosted: HostedRunner?) {
        self.hosted = hosted
    }

    /// Whether the harness may activate the copy after a focus loss (hosted only).
    public var reactivatesAfterLoss: Bool {
        hosted != nil
    }

    /// Resumes of one interrupted check.
    public var maxResumes: Int {
        hosted == nil ? Limits.maxCheckResumes : Limits.hostedRowRetries
    }

    /// The run's focus guard limit (`FocusGuard.maxLosses`).
    public var maxFocusLosses: Int {
        hosted == nil ? Limits.maxFocusLosses : Limits.hostedMaxFocusLosses
    }

    /// How long a wait for the copy lasts before the check is NOT RUN.
    public var waitPolicy: FocusWaitPolicy {
        hosted == nil ? FocusWaitPolicy() : FocusWaitPolicy(limit: Timing.hostedFocusWaitLimit)
    }

    /// After `FocusRegainer.reactivateHosted` and its bounded wait (`Timing.reactivateWait`).
    public func afterReactivation(frontmostBundleID: String?, copyBundleID: String) -> Decision {
        if frontmostBundleID == copyBundleID {
            return .retry
        }
        return .notRun(Self.stillNotFrontmostReason(frontmostBundleID: frontmostBundleID))
    }

    /// Keeps `FocusRegainPolicy.notFrontmostReason` first (`RunSummary` exit 2).
    public static func stillNotFrontmostReason(frontmostBundleID: String?) -> String {
        "\(FocusRegainPolicy.notFrontmostReason) after a hosted re-activation (frontmost: "
            + "\(frontmostBundleID ?? "none")); this row only, the next rows go on"
    }
}
