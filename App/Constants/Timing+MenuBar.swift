import Foundation

/// Durations of the menu bar's AI sessions (steps 51, 52).
extension Timing {
    /// The popover's clock tick while it is open: the rows' times ("2 min") count whole minutes, so one tick a minute
    /// keeps them right; nothing ticks while the popover is closed.
    static let menuBarSessionsRefresh: Duration = .seconds(60)
    /// How recent a tab's last output must be for its row to read Working when nothing better says (step 52,
    /// `MenuBarSessionRules`): an agent at work redraws its spinner many times a second.
    static let menuBarOutputRecency: Duration = .seconds(10)
    /// The least time between two samples of an AI session's context (G6, `AgentContextSampler`); the probe round
    /// reads the facts more often (`projectRailActivityPollInterval`).
    static let agentContextSampleInterval: Duration = .seconds(30)
}
