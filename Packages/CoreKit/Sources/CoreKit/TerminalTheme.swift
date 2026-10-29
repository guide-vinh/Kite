/// The colors of a terminal session: default text and background, cursor, selection and the 16 ANSI colors.
public struct TerminalTheme: Sendable, Equatable {
    public let foreground: TerminalColor
    public let background: TerminalColor
    public let cursor: TerminalColor
    /// Selection fill; may be translucent (drawn over the background).
    public let selection: TerminalColor
    public let ansi: TerminalANSIPalette

    public init(
        foreground: TerminalColor,
        background: TerminalColor,
        cursor: TerminalColor,
        selection: TerminalColor,
        ansi: TerminalANSIPalette
    ) {
        self.foreground = foreground
        self.background = background
        self.cursor = cursor
        self.selection = selection
        self.ansi = ansi
    }
}
