import Foundation

/// Focus-safe mode (brief LC4): what to do with one check, and with the queue after the first pass. Pure: the caller
/// reads the session and the frontmost app fresh before every decision.
public struct FocusQueuePolicy: Sendable, Equatable {
    public enum Start: Sendable, Equatable {
        /// Run it now.
        case run
        /// The screen is locked: a hard pause for every check.
        case pauseLocked
        /// Another app is frontmost and the check needs input: queue it, "waiting for focus".
        case queue(String)
    }

    public enum QueueStep: Sendable, Equatable {
        /// The copy is frontmost: run the next queued check.
        case runNext
        case pauseLocked
        /// Poll again after `poll`.
        case wait
        /// The queue waited `limit` in all: the rest stays QUEUED.
        case stop(String)
    }

    public let poll: Duration
    public let limit: Duration

    public init(poll: Duration = Timing.focusWaitPoll, limit: Duration = Timing.focusQueueLimit) {
        self.poll = poll
        self.limit = limit
    }

    public static func queuedReason(frontmostBundleID: String?) -> String {
        "\(CheckOutcome.waitingForFocus): needs input and the copy was not frontmost "
            + "(frontmost: \(frontmostBundleID ?? "none")); nothing was activated"
    }

    public func start(
        _ need: CheckInputNeed,
        frontmostBundleID: String?,
        copyBundleID: String,
        sessionUsable: Bool
    ) -> Start {
        guard sessionUsable else { return .pauseLocked }
        if need == .readOnly || frontmostBundleID == copyBundleID {
            return .run
        }
        return .queue(Self.queuedReason(frontmostBundleID: frontmostBundleID))
    }

    /// `waited`: the time the queue spent polling so far (lock pauses excluded).
    public func next(
        frontmostBundleID: String?,
        copyBundleID: String,
        sessionUsable: Bool,
        waited: Duration
    ) -> QueueStep {
        guard sessionUsable else { return .pauseLocked }
        if frontmostBundleID == copyBundleID {
            return .runNext
        }
        guard waited < limit else {
            return .stop("\(CheckOutcome.waitingForFocus): the copy was not brought to the front in \(limit) "
                + "after the first pass (frontmost: \(frontmostBundleID ?? "none")); nothing was activated")
        }
        return .wait
    }
}
