/// Durations used by TerminalKit (CLAUDE.md §4: no inline magic numbers).
enum TerminalKitTiming {
    /// After `terminate()`, how long the shell gets to exit (PTY closed + SIGTERM) before SIGKILL.
    static let terminationGracePeriod: Duration = .seconds(2)
    /// Half a blink period of the terminal cursor: how long it stays on, then off (ADR 0031 D6).
    static let cursorBlinkInterval: Duration = .milliseconds(530)
    /// How often a selection drag outside the view scrolls the viewport and extends the selection (brief T11 B).
    static let selectionAutoScrollInterval: Duration = .milliseconds(50)
}
