import Foundation

/// ATTENTION (PLAN-021 track 3) A3.script verbs.
extension Timing {
    /// How long a board, panel, status or mark reading may take to reach what a step expects (states follow the
    /// stubs' cues and the rail poller).
    public static let attentionStateWait: Duration = .seconds(20)
    /// How long the account usage may take to follow a report or a reset: Kite reads it every 30 s.
    public static let usageWait: Duration = .seconds(50)
    /// How long a jump may take to put the keyboard in the row's tab (`expect-focused-tab`).
    public static let attentionFocusWait: Duration = .seconds(5)
    /// The poll interval while timing a click → focus (A8): at most 5 ms between readings.
    public static let attentionTimingPoll: Duration = .milliseconds(5)
    /// How long the timing verb waits for the focus before it gives up.
    public static let attentionTimingLimit: Duration = .seconds(3)
}

/// ATTENTION (PLAN-021 track 3) A3.script verbs.
extension Limits {
    /// A8: board row click → tab focused, the brief's budget.
    public static let attentionJumpBudget: Duration = .milliseconds(100)
}
