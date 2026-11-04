import Foundation

/// Default values for terminal behaviour that users or programs may change (CLAUDE.md §4).
public enum TerminalDefaults {
    /// Default scrollback length in lines (DECISIONS 2026-11-04 Q1).
    public static let scrollbackLines: Int = 10000
    /// Smallest scrollback length the setting accepts, in lines (DECISIONS 2026-11-04 Q1).
    public static let minScrollbackLines: Int = 1000
    /// Largest scrollback length the setting accepts, in lines (DECISIONS 2026-11-04 Q1).
    public static let maxScrollbackLines: Int = 100_000
    /// Columns between default tab stops (ADR 0031 D4).
    public static let tabStopInterval: Int = 8
}
