/// Every duration and debounce interval used by the app.
enum Timing {
    /// Idle time after the last divider move before pane sizes are written to settings.
    static let layoutSaveDebounce: Duration = .milliseconds(500)
}
