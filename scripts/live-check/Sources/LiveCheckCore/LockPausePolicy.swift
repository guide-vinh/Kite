import Foundation

/// Brief LC2-p5 item 4: a locked screen pauses the run (poll `Timing.lockPollInterval`, at most
/// `Timing.lockPauseLimit`) and the current check then starts again from its start. Only when the limit passes do the
/// remaining checks become NOT RUN, with `limitReason`. A lock never aborts the run.
public struct LockPausePolicy: Sendable, Equatable {
    public enum Decision: Sendable, Equatable {
        /// The session is usable: go on.
        case proceed
        /// Still locked: poll again after `poll`.
        case wait
        /// Locked for the whole limit: the remaining checks are NOT RUN with this reason.
        case giveUp(String)
    }

    public let poll: Duration
    public let limit: Duration

    public init(poll: Duration = Timing.lockPollInterval, limit: Duration = Timing.lockPauseLimit) {
        self.poll = poll
        self.limit = limit
    }

    /// Starts with `SessionLockState.lockedReason`, so such NOT RUN lines make the run exit 2 (`RunSummary`).
    public var limitReason: String {
        "\(SessionLockState.lockedReason); still locked after \(limit) of pause"
    }

    public func decide(sessionUsable: Bool, elapsed: Duration) -> Decision {
        if sessionUsable {
            return .proceed
        }
        return elapsed >= limit ? .giveUp(limitReason) : .wait
    }
}
