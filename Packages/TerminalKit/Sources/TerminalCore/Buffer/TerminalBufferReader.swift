import Foundation

/// Read-only access to a screen's lines by absolute line number (brief T11 A2), for selection, copy and find.
///
/// Built from a `TerminalScreen` value: a copy-on-write copy, cheap to take under the engine's lock and safe to read
/// on any thread afterwards. Absolute numbers follow `TerminalScreen.firstLineNumber`: the scrollback's lines first
/// (oldest first), then the screen's rows.
///
/// [design choice] On the alternate screen, `lineRange` covers only the screen rows: the scrollback belongs to the
/// normal screen and is not shown, so it can be neither selected nor copied there. The rows keep the numbers they
/// would have on the normal screen (`screenFirstLine` onwards).
public struct TerminalBufferReader: Sendable {
    private let screen: TerminalScreen

    /// A reader over `screen` as it is now.
    public init(screen: TerminalScreen) {
        self.screen = screen
    }

    /// The width of every line.
    public var columns: Int {
        screen.columns
    }

    /// True when the alternate screen is shown (the scrollback is then outside `lineRange`).
    public var isAlternateScreen: Bool {
        screen.isAlternateScreenActive
    }

    /// The absolute number of the oldest scrollback line (`TerminalScreen.firstLineNumber`).
    public var firstLineNumber: Int {
        screen.firstLineNumber
    }

    /// The absolute number of the screen's first row.
    public var screenFirstLine: Int {
        screen.firstLineNumber + screen.scrollbackCount
    }

    /// The absolute numbers of the lines that can be read: scrollback and screen rows on the normal screen, only the
    /// screen rows on the alternate screen.
    public var lineRange: Range<Int> {
        let start = isAlternateScreen ? screenFirstLine : firstLineNumber
        return start ..< screenFirstLine + screen.rows
    }

    /// The line with absolute number `number`, or `nil` outside `lineRange`.
    public func line(_ number: Int) -> TerminalBufferLine? {
        guard lineRange.contains(number) else {
            return nil
        }
        let row = number - screenFirstLine
        if row >= 0 {
            return TerminalBufferLine(row: screen.row(at: row), links: screen.hyperlinks)
        }
        let index = number - firstLineNumber
        return TerminalBufferLine(scrollbackLine: screen.scrollbackLine(at: index), columns: columns)
    }

    /// The line with absolute number `number` in drawable form, its styles and links resolved into local tables
    /// (`TerminalDisplayRow`), or `nil` outside `lineRange`.
    public func displayRow(_ number: Int) -> TerminalDisplayRow? {
        guard lineRange.contains(number) else {
            return nil
        }
        let row = number - screenFirstLine
        let line = row >= 0
            ? TerminalScrollbackLine(row: screen.row(at: row), styles: screen.styles, links: screen.hyperlinks)
            : screen.scrollbackLine(at: number - firstLineNumber)
        return line.displayRow(columns: columns)
    }
}
