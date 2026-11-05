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

    // MARK: Motion (design round 2 motion table; hover-in 120 ms from round 3)

    /// Hover in (a terminal tab's close button appearing).
    static let hoverIn: TimeInterval = 0.12
    /// Hover out (the close button fading away).
    static let hoverOut: TimeInterval = 0.15
    /// A floating panel's shadow moving between its resting and focused elevation (Floating Glass spec §8; instant with
    /// Reduce Motion).
    static let panelFocus: TimeInterval = 0.15
    /// The raised chip moving to the newly selected editor tab or terminal pill (`matchedGeometryEffect`, easeOut).
    static let chipMove: TimeInterval = 0.18
    /// With Reduce Motion: the chip cross-fades in place instead of moving.
    static let chipCrossFade: TimeInterval = 0.12
    /// A chip sinking while pressed (easeOut; instant with Reduce Motion).
    static let chipPress: TimeInterval = 0.08
}
