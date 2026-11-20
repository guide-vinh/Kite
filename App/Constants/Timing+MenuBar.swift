import Foundation

/// Durations of the menu bar's AI sessions (step 51).
extension Timing {
    /// The popover's clock tick while it is open: the rows' times ("2 min") count whole minutes, so one tick a minute
    /// keeps them right; nothing ticks while the popover is closed.
    static let menuBarSessionsRefresh: Duration = .seconds(60)
}
