import Foundation

/// Durations of the menu bar's AI sessions (steps 51, 52).
extension Timing {
    /// The popover's clock tick while it is open: the rows' times ("2 min") count whole minutes, so one tick a minute
    /// keeps them right; nothing ticks while the popover is closed.
    static let menuBarSessionsRefresh: Duration = .seconds(60)
    /// How recent a tab's last output must be for its row to read Working when nothing better says (step 52,
    /// `MenuBarSessionRules`): an agent at work redraws its spinner many times a second.
    static let menuBarOutputRecency: Duration = .seconds(10)
    /// How often the account usage is read while the menu bar icon is shown; sooner when a window resets.
    static let accountUsageRefresh: Duration = .seconds(30)
    /// A usage value whose last API response is this old is shown as old ("~62%", "Updated at"): half an hour of work
    /// can move the 5-hour window
    /// by a tenth.
    static let accountUsageStaleAfter: TimeInterval = 30 * 60
    /// The least time between two samples of an AI session's context (G6, `AgentContextSampler`); the probe round
    /// reads the facts more often (`projectRailActivityPollInterval`).
    static let agentContextSampleInterval: Duration = .seconds(30)
}
