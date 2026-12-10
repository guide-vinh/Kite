import CoreKit

/// One terminal tab's agent state machine (step 50 A3). Pure, no timers: the caller passes the time.
///
/// Two facts make the state: whether the program is working (OSC 9;4 set, indeterminate, error or warning, until 9;4
/// remove, the program's end, or `staleInterval` without output or 9;4) and whether it needs the user (raised by the
/// caller for a tab the user does not see; cleared when seen or typed in). Needing the user wins; once it clears, a
/// program still working shows as working again.
struct TerminalAgentTracker: Sendable, Equatable {
    let staleInterval: Duration
    private(set) var isWorking = false
    /// The last percentage the program sent while working; `nil` when unknown.
    private(set) var progress: Int?
    private(set) var needsAttention = false
    /// The last 9;4 or output while working.
    private(set) var lastActivity: ContinuousClock.Instant?

    init(staleInterval: Duration = Timing.terminalAgentWorkingStale) {
        self.staleInterval = staleInterval
    }

    var state: TerminalAgentState {
        if needsAttention {
            return .needsAttention
        }
        return isWorking ? .working(progress: progress) : .idle
    }

    /// When the working state goes stale without more activity; `nil` while not working.
    var staleDeadline: ContinuousClock.Instant? {
        guard isWorking, let lastActivity else {
            return nil
        }
        return lastActivity + staleInterval
    }

    /// OSC 9;4. Error and warning without a value keep the last percentage.
    mutating func receive(_ report: TerminalAgentProgress, now: ContinuousClock.Instant) {
        switch report {
        case .remove:
            agentEnded()
            return
        case let .set(percent):
            progress = percent
        case let .error(percent), let .warning(percent):
            progress = percent ?? progress
        case .indeterminate:
            progress = nil
        }
        isWorking = true
        lastActivity = now
    }

    /// Output keeps a working program from going stale; it never starts the working state.
    mutating func noteOutput(now: ContinuousClock.Instant) {
        if isWorking {
            lastActivity = now
        }
    }

    mutating func raiseAttention() {
        needsAttention = true
    }

    /// The tab was seen, or the user typed in it.
    mutating func clearAttention() {
        needsAttention = false
    }

    /// The program ended (its command finished, the shell exited) or sent 9;4 remove.
    mutating func agentEnded() {
        isWorking = false
        progress = nil
        lastActivity = nil
    }

    /// Ends the working state when `now` is past `staleDeadline`; `true` when it ended.
    mutating func expire(now: ContinuousClock.Instant) -> Bool {
        guard let staleDeadline, now >= staleDeadline else {
            return false
        }
        agentEnded()
        return true
    }
}
