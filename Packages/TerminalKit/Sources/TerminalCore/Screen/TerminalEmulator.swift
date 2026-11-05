import Foundation

/// A `VTParser` feeding a `TerminalScreen`: raw PTY bytes in, screen state out (ADR 0031 D1).
public struct TerminalEmulator: Sendable {
    public private(set) var screen: TerminalScreen
    private var parser = VTParser()

    /// A blank screen of `columns` × `rows` keeping up to `scrollbackLines` lines of scrollback (each clamped as in
    /// `TerminalScreen.init`).
    public init(columns: Int, rows: Int, scrollbackLines: Int = TerminalDefaults.scrollbackLines) {
        screen = TerminalScreen(columns: columns, rows: rows, scrollbackLines: scrollbackLines)
    }

    /// A blank screen with the scrollback and style table caps given as is (tests use small caps).
    init(columns: Int, rows: Int, scrollbackLineCap: Int, maxScrollbackBytes: Int, maxStyles: Int) {
        screen = TerminalScreen(
            columns: columns,
            rows: rows,
            scrollbackLineCap: scrollbackLineCap,
            maxScrollbackBytes: maxScrollbackBytes,
            maxStyles: maxStyles
        )
    }

    /// Parses `bytes` and applies each action to the screen as it is produced (no intermediate action array).
    public mutating func feed(_ bytes: some Sequence<UInt8>) {
        // The parser is moved out while it runs so the sink can mutate `screen` without overlapping access to
        // `self`; a new `VTParser()` holds no buffers, so the swap copies nothing.
        var activeParser = parser
        parser = VTParser()
        activeParser.feed(bytes) { action in
            screen.apply(action)
        }
        parser = activeParser
    }

    /// Resizes the screen without reflow (see `TerminalScreen.resize(columns:rows:)`); the parser state is kept.
    public mutating func resize(columns: Int, rows: Int) {
        screen.resize(columns: columns, rows: rows)
    }

    /// The style of the cell at `row`, `column` (0-based, must be inside the screen).
    public func style(atRow row: Int, column: Int) -> TerminalStyle {
        screen.style(atRow: row, column: column)
    }

    /// The style of `cell`, a cell of this emulator's screen.
    public func style(of cell: TerminalCell) -> TerminalStyle {
        screen.style(of: cell)
    }

    /// Lines in the scrollback.
    public var scrollbackCount: Int {
        screen.scrollbackCount
    }

    /// The scrollback line at `index`, 0 = oldest (see `TerminalScreen.scrollbackLine(at:)`).
    public func scrollbackLine(at index: Int) -> TerminalScrollbackLine {
        screen.scrollbackLine(at: index)
    }

    /// Returns what changed on the screen since the last call and clears it.
    public mutating func takeChanges() -> TerminalScreenChanges {
        screen.takeChanges()
    }
}
