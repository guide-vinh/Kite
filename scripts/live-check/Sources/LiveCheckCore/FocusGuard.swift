import Foundation

/// Decides, before every input event, whether the copy is frontmost. One guard per run: its loss count spans checks,
/// and the `Limits.maxFocusLosses`-th loss aborts the run. A missing frontmost app (`nil`) counts as a loss.
public struct FocusGuard: Sendable, Equatable {
    public let expectedBundleID: String
    public let maxLosses: Int
    public private(set) var losses = 0

    public init(identity: CopyIdentity, maxLosses: Int = Limits.maxFocusLosses) {
        expectedBundleID = identity.bundleID
        self.maxLosses = maxLosses
    }

    public var isExhausted: Bool {
        losses >= maxLosses
    }

    public mutating func evaluate(frontmostBundleID: String?) -> FocusDecision {
        if isExhausted {
            return .abortRun("focus was already lost \(losses) times in this run")
        }
        if let frontmostBundleID, frontmostBundleID == expectedBundleID {
            return .proceed
        }
        return recordLoss(frontmostBundleID: frontmostBundleID)
    }

    /// Counts one loss without asking whether the copy is frontmost (`FocusRegainPolicy` decided that already).
    public mutating func recordLoss(frontmostBundleID: String?) -> FocusDecision {
        if isExhausted {
            return .abortRun("focus was already lost \(losses) times in this run")
        }
        losses += 1
        let found = frontmostBundleID ?? "no frontmost app"
        if isExhausted {
            return .abortRun("focus lost \(losses) times (last frontmost: \(found))")
        }
        return .failCheck("focus lost: frontmost is \(found), not \(expectedBundleID)")
    }
}
