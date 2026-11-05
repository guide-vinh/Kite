import Foundation

/// Every duration and debounce interval used by the app.
enum Timing {
    /// Idle time after the last divider move before pane sizes are written to settings.
    static let layoutSaveDebounce: Duration = .milliseconds(500)
    /// Debounce of file system events before the tree and the git panel refresh. Short enough that a change is
    /// visible in both well within a second (FSEvents latency + this + one listing + one `git status`).
    static let fileEventDebounce: Duration = .milliseconds(200)
    /// Idle time after the last change of the Find in Files query or options before the search runs: one `git grep`
    /// per pause in typing, not per keystroke.
    static let findInFilesDebounce: Duration = .milliseconds(300)
    /// Search Everywhere's double-⇧ (`DoubleShiftDetector`): each Shift tap must be shorter than this, and the second
    /// tap must start within this after the first one ended. IntelliJ's double-modifier window is about as long; a
    /// Shift held for a capital letter takes longer.
    static let doubleShiftInterval: Duration = .milliseconds(400)

    // MARK: Motion (design round 2 motion table; hover-in 120 ms from round 3)

    /// Active terminal tab indicator moving to the newly selected tab (spring response).
    static let tabIndicator: TimeInterval = 0.25
    /// Damping of the tab indicator spring: no overshoot.
    static let tabIndicatorDamping: Double = 0.9
    /// With Reduce Motion: the indicator cross-fades in place instead of moving.
    static let tabIndicatorReducedMotion: TimeInterval = 0.15
    /// Hover in (a terminal tab's close button appearing).
    static let hoverIn: TimeInterval = 0.12
    /// Hover out (the close button fading away).
    static let hoverOut: TimeInterval = 0.15
}
