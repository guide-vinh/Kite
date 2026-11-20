import Foundation

/// The colours OSC 10, 11 and 12 queries are answered with (TE-SEQ-32): the theme's default foreground, background
/// and cursor colour. The host updates them when the theme changes.
public struct TerminalReportColors: Sendable, Equatable {
    public var foreground: TerminalRGB
    public var background: TerminalRGB
    public var cursor: TerminalRGB

    public init(
        foreground: TerminalRGB = TerminalDefaults.reportForeground,
        background: TerminalRGB = TerminalDefaults.reportBackground,
        cursor: TerminalRGB = TerminalDefaults.reportCursor
    ) {
        self.foreground = foreground
        self.background = background
        self.cursor = cursor
    }

    /// Dark or light, from `background` (what the colour-scheme report, DEC mode 2031, answers).
    public var colorScheme: TerminalColorScheme {
        TerminalColorScheme(background: background)
    }
}
