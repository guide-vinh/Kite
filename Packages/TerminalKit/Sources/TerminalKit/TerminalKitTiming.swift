/// Durations used by TerminalKit (CLAUDE.md §4: no inline magic numbers).
enum TerminalKitTiming {
    /// After `terminate()`, how long the shell gets to exit (PTY closed + SIGTERM) before SIGKILL.
    static let terminationGracePeriod: Duration = .seconds(2)
    /// Half a blink period of the terminal cursor: how long it stays on, then off (ADR 0031 D6).
    static let cursorBlinkInterval: Duration = .milliseconds(530)
    /// Longest time the view holds frames while a program has synchronized output (mode 2026) set; then it publishes
    /// anyway (spec TE-SEQ-19 / TE-REN-06: at most 150 ms).
    static let synchronizedOutputTimeout: Duration = .milliseconds(150)
}
