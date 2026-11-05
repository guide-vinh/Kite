/// Named values of `KiteTerminalSession` (CLAUDE.md §4: no inline literals).
enum KiteTerminalDefaults {
    /// Columns of the first window size when the view has no frame yet (the classic 80 × 24 terminal).
    static let columns = 80
    /// Rows of the first window size when the view has no frame yet.
    static let rows = 24
    /// Frames a message the session writes into its own screen (a start failure): carriage return + line feed, so
    /// the message starts and ends at column 1 whatever the screen held.
    static let messageLineBreak = "\r\n"
}
