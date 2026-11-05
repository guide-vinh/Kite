import TerminalCore

/// Where the screen sits in the buffer's absolute line numbers (brief T11 B), read under the engine lock together
/// with a frame so the viewport and the selection see the same state as the rows they draw.
struct TerminalLineNumbers: Sendable, Equatable {
    /// The absolute number of the screen's first row (`TerminalBufferReader.screenFirstLine`).
    var screenFirstLine: Int
    /// The absolute number of the oldest scrollback line (`TerminalScreen.firstLineNumber`).
    var firstLineNumber: Int
    /// Lines in the scrollback.
    var scrollbackCount: Int
    /// The alternate screen is shown (its scrollback is not).
    var isAlternateScreen: Bool
    /// Screen rows.
    var rows: Int

    init(screen: TerminalScreen) {
        firstLineNumber = screen.firstLineNumber
        scrollbackCount = screen.scrollbackCount
        screenFirstLine = screen.firstLineNumber + screen.scrollbackCount
        isAlternateScreen = screen.isAlternateScreenActive
        rows = screen.rows
    }

    init(
        screenFirstLine: Int = 0,
        firstLineNumber: Int = 0,
        scrollbackCount: Int = 0,
        isAlternateScreen: Bool = false,
        rows: Int = 0
    ) {
        self.screenFirstLine = screenFirstLine
        self.firstLineNumber = firstLineNumber
        self.scrollbackCount = scrollbackCount
        self.isAlternateScreen = isAlternateScreen
        self.rows = rows
    }
}
