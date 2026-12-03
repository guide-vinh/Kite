/// Durations of the Coordinator dashboard (HUBV2).
extension Timing {
    /// The quiet time after a change in the hub folder or a project's `docs/slp/` before the dashboard reads the files
    /// again (the watcher's debounce): a coordinator writes `ledger.md` in a few quick saves.
    static let hubDashboardRefreshDebounce: Duration = .milliseconds(400)
}
