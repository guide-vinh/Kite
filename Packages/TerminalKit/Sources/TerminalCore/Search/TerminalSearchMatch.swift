import Foundation

/// One occurrence of a find query (brief T12 A4): the cells it covers, possibly over several rows of a logical line.
public struct TerminalSearchMatch: Sendable, Equatable {
    /// The cells, one non-empty half-open range per line in reading order: `lowerBound` is the first cell,
    /// `upperBound` the column just past the last cell on that line (same line).
    public let cellRanges: [Range<TerminalTextPosition>]

    public init(cellRanges: [Range<TerminalTextPosition>]) {
        self.cellRanges = cellRanges
    }

    /// The first cell of the match (inclusive).
    public var start: TerminalTextPosition {
        cellRanges.first?.lowerBound ?? TerminalTextPosition(line: 0, column: 0)
    }

    /// The end of the match, **exclusive**: on the line of the last cell, the column just past it (it may equal the
    /// screen's width). Same convention as T11's caret boundaries.
    public var end: TerminalTextPosition {
        cellRanges.last?.upperBound ?? start
    }
}
