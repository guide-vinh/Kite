/// Durations used by TerminalKit (CLAUDE.md §4: no inline magic numbers).
enum TerminalKitTiming {
    /// After `terminate()`, how long the shell gets to exit (PTY closed + SIGTERM) before SIGKILL.
    static let terminationGracePeriod: Duration = .seconds(2)
}
