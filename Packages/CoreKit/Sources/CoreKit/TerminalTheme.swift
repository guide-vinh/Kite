/// The colors of a terminal session: default text and background, cursor, selection and the 16 ANSI colors, plus the
/// find bar's card colours.
public struct TerminalTheme: Sendable, Equatable {
    public let foreground: TerminalColor
    public let background: TerminalColor
    public let cursor: TerminalColor
    /// Selection fill; may be translucent (drawn over the background).
    public let selection: TerminalColor
    public let ansi: TerminalANSIPalette
    /// The find bar's card colours; `nil` draws the bar in the system's semantic colours. An engine whose find UI is
    /// not Kite's (SwiftTerm draws its own bar) ignores it.
    public let findBar: TerminalFindBarColors?

    public init(
        foreground: TerminalColor,
        background: TerminalColor,
        cursor: TerminalColor,
        selection: TerminalColor,
        ansi: TerminalANSIPalette,
        findBar: TerminalFindBarColors? = nil
    ) {
        self.foreground = foreground
        self.background = background
        self.cursor = cursor
        self.selection = selection
        self.ansi = ansi
        self.findBar = findBar
    }
}
