/// Every duration and debounce interval used by the app.
enum Timing {
    /// Idle time after the last divider move before pane sizes are written to settings.
    static let layoutSaveDebounce: Duration = .milliseconds(500)
    /// Debounce of file system events before the tree and the git panel refresh. Short enough that a change is
    /// visible in both well within a second (FSEvents latency + this + one listing + one `git status`).
    static let fileEventDebounce: Duration = .milliseconds(200)
}
