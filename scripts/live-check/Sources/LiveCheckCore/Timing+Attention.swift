import Foundation

/// ATTENTION (PLAN-021 track 3) A3.script verbs.
public extension Timing {
    /// How long a board, panel, status or mark reading may take to reach what a step expects (states follow the
    /// stubs' cues and the rail poller).
    static let attentionStateWait: Duration = .seconds(20)
    /// How long the account usage may take to follow a report or a reset: Kite reads it every 30 s.
    static let usageWait: Duration = .seconds(50)
    /// How long a jump may take to put the keyboard in the row's tab (`expect-focused-tab`).
    static let attentionFocusWait: Duration = .seconds(5)
    /// The poll interval while timing a click → focus (A8): at most 5 ms between readings.
    static let attentionTimingPoll: Duration = .milliseconds(5)
    /// How long the timing verb waits for the focus before it gives up.
    static let attentionTimingLimit: Duration = .seconds(3)
}

/// ATTENTION (PLAN-021 track 3) A3.script verbs.
public extension Limits {
    /// A8: board row click → tab focused, the brief's budget.
    static let attentionJumpBudget: Duration = .milliseconds(100)
}
