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
    /// Cursor style at power-on and for DECSCUSR 0 unless the host configures another: a blinking block, xterm's
    /// power-on cursor (xterm `ctlseqs` DECSCUSR: 0 and 1 are both a blinking block).
    public static let cursorStyle = ScreenCursorStyle(shape: .block, blinking: true)
    /// OSC 10 answer until the host passes its theme: black, xterm's default foreground.
    public static let reportForeground = TerminalRGB(red: 0, green: 0, blue: 0)
    /// OSC 11 answer until the host passes its theme: white, xterm's default background.
    public static let reportBackground = TerminalRGB(red: 255, green: 255, blue: 255)
    /// OSC 12 answer until the host passes its theme: the default foreground.
    public static let reportCursor = reportForeground
    /// Characters that count as part of a word for double-click selection, besides Unicode letters and digits
    /// (brief T11 A6, ADR 0031 D7): `_ - . ~ / : @ + %`, so a path (`~/src/kite-app`), a file name with an extension,
    /// a `host:port`, an e-mail address, a version (`1.2.3+4`) or a percent-encoded URL part selects whole.
    public static let wordCharacters = "_-.~/:@+%"
}
