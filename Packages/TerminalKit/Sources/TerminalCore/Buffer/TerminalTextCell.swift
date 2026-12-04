import Foundation

/// One character of a line as find and link detection read it (brief T12 A2/A4): its absolute line, the column of
/// its head cell, the column after it, and its scalars (a whole cluster; a wide character once, over two columns).
/// Public so that a view outside TerminalCore can hand its own buffer's text to `TerminalPathLocationDetector`
/// (brief 49 P3).
public struct TerminalTextCell: Sendable, Equatable {
    /// Absolute line number (`TerminalBufferReader`, or the other engine's buffer row).
    public let line: Int
    /// The head column.
    public let column: Int
    /// The column after the character (exclusive): `column + 2` for a wide character, `column + 1` otherwise.
    public let end: Int
    /// The character or whole cluster.
    public let scalars: [Unicode.Scalar]

    public init(line: Int, column: Int, end: Int, scalars: [Unicode.Scalar]) {
        self.line = line
        self.column = column
        self.end = end
        self.scalars = scalars
    }

    /// The cells `cells` cover, one half-open range per line (reading order): from the first cell's column to the
    /// column after the last cell on that line. `cells` must be in reading order.
    static func ranges(of cells: some Collection<TerminalTextCell>) -> [Range<TerminalTextPosition>] {
        var ranges: [Range<TerminalTextPosition>] = []
        var first: TerminalTextCell?
        var last: TerminalTextCell?
        for cell in cells {
            if let start = first, let previous = last, previous.line != cell.line {
                ranges.append(range(from: start, to: previous))
                first = cell
            } else if first == nil {
                first = cell
            }
            last = cell
        }
        if let start = first, let previous = last {
            ranges.append(range(from: start, to: previous))
        }
        return ranges
    }

    private static func range(from first: TerminalTextCell, to last: TerminalTextCell) -> Range<TerminalTextPosition> {
        let lower = TerminalTextPosition(line: first.line, column: first.column)
        let upper = TerminalTextPosition(line: last.line, column: max(last.end, first.column))
        return lower ..< upper
    }
}
