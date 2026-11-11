import Foundation

/// Bounded focus regain between checks. Before each implemented check: the copy frontmost → proceed; otherwise, while
/// fewer than `maxReactivations` re-activations were used in this run, one `activate()` of the copy; when that does
/// not make it frontmost, or no re-activation is left, the check is not run and the `FocusGuard` counts a loss (so
/// the guard's `maxFocusLosses` abort still holds). A successful re-activation counts no loss.
public struct FocusRegainPolicy: Sendable, Equatable {
    /// The check's result when the copy cannot be made frontmost.
    public static let notFrontmostReason = "copy not frontmost"

    public let maxReactivations: Int
    public private(set) var reactivations = 0

    public init(maxReactivations: Int = Limits.maxReactivations) {
        self.maxReactivations = maxReactivations
    }

    public var hasReactivationLeft: Bool {
        reactivations < maxReactivations
    }

    public mutating func beforeCheck(
        frontmostBundleID: String?,
        focusGuard: inout FocusGuard
    ) -> FocusRegainDecision {
        if focusGuard.isExhausted {
            return .abortRun("focus was already lost \(focusGuard.losses) times in this run")
        }
        if frontmostBundleID == focusGuard.expectedBundleID {
            return .proceed
        }
        guard hasReactivationLeft else {
            return loss(frontmostBundleID, &focusGuard)
        }
        reactivations += 1
        return .reactivate(attempt: reactivations, limit: maxReactivations)
    }

    /// A fresh relaunch after a broken check that activates the copy while it was not frontmost
    /// (`FreshStartPolicy`): takes one re-activation. `false` (nothing taken) when none is left.
    public mutating func useReactivation() -> Bool {
        guard hasReactivationLeft else { return false }
        reactivations += 1
        return true
    }

    /// After the one `activate()` asked for by `beforeCheck`'s `.reactivate`, and the bounded wait.
    public func afterReactivation(frontmostBundleID: String?, focusGuard: inout FocusGuard) -> FocusRegainDecision {
        if frontmostBundleID == focusGuard.expectedBundleID, !focusGuard.isExhausted {
            return .proceed
        }
        return loss(frontmostBundleID, &focusGuard)
    }

    private func loss(_ frontmostBundleID: String?, _ focusGuard: inout FocusGuard) -> FocusRegainDecision {
        switch focusGuard.recordLoss(frontmostBundleID: frontmostBundleID) {
        case .proceed, .failCheck:
            .notRun(Self.notFrontmostReason)
        case let .abortRun(reason):
            .abortRun(reason)
        }
    }
}
