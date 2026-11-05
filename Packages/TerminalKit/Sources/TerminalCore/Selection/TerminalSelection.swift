import Foundation

/// A text selection over absolute line numbers (brief T11 A6, TE-IN-09, ADR 0031 D7). Value type; the view keeps
/// one and clears it on resize, on a screen switch and when `isAffected(by:screenFirstLine:firstLineNumber:)` says
/// so.
///
/// Positions passed in mean different things per granularity:
/// - `.character`: caret boundaries, column `0 … columns` (the boundary before that cell; the view rounds the
///   pointer to the nearest cell edge). The selection is the cells from `start` up to, not including, `end`, in
///   reading order; a boundary inside a wide character moves out so the character is selected whole.
/// - `.word` and `.line`: the cell under the pointer (column `0 ..< columns`; a wide tail means its head). Both ends
///   snap to whole words (`TerminalWordClass` runs across soft wraps) or whole logical lines.
///
/// Rectangular selections (⌥-drag, `.character` only) cover the same column range on every line from `start.line`
/// to `end.line`.
public struct TerminalSelection: Sendable, Equatable {
    public let granularity: TerminalSelectionGranularity
    public let isRectangular: Bool
    /// The span the selection started with: an empty span at the anchor boundary for `.character`, the word or
    /// logical line for `.word` and `.line`. `extend(to:in:)` always keeps it selected.
    private let anchorStart: TerminalTextPosition
    private let anchorEnd: TerminalTextPosition
    /// First selected position (stream: the first cell; rectangle: top line and left column).
    public private(set) var start: TerminalTextPosition
    /// The boundary after the last selected position (stream: the cell after the last; rectangle: bottom line and the
    /// column after the right edge).
    public private(set) var end: TerminalTextPosition

    private init(
        granularity: TerminalSelectionGranularity,
        isRectangular: Bool,
        anchor: (start: TerminalTextPosition, end: TerminalTextPosition)
    ) {
        self.granularity = granularity
        self.isRectangular = isRectangular
        anchorStart = anchor.start
        anchorEnd = anchor.end
        start = anchor.start
        end = anchor.end
    }

    /// A selection started at `position` (a click): empty for `.character`, the word or logical line under it for
    /// `.word` and `.line`. `rectangular` applies to `.character` only. `position` is clamped to `reader`.
    public static func begin(
        at position: TerminalTextPosition,
        granularity: TerminalSelectionGranularity,
        rectangular: Bool = false,
        in reader: TerminalBufferReader
    ) -> TerminalSelection {
        let span = Self.span(at: position, granularity: granularity, in: reader)
        return TerminalSelection(
            granularity: granularity,
            isRectangular: rectangular && granularity == .character,
            anchor: span
        )
    }

    /// Every line of `reader` (scrollback and screen on the normal screen) as one stream selection (Select All).
    public static func all(in reader: TerminalBufferReader) -> TerminalSelection {
        let range = reader.lineRange
        let span = (
            start: TerminalTextPosition(line: range.lowerBound, column: 0),
            end: TerminalTextPosition(line: max(range.upperBound - 1, range.lowerBound), column: reader.columns)
        )
        return TerminalSelection(granularity: .character, isRectangular: false, anchor: span)
    }

    /// Moves the selection's free end to `position` (a drag or a Shift-click); the anchor's span stays selected and,
    /// for `.word` and `.line`, the new end snaps to the word or line under `position`.
    public mutating func extend(to position: TerminalTextPosition, in reader: TerminalBufferReader) {
        let head = Self.span(at: position, granularity: granularity, in: reader)
        if isRectangular {
            start = TerminalTextPosition(
                line: min(anchorStart.line, head.start.line),
                column: min(anchorStart.column, head.start.column)
            )
            end = TerminalTextPosition(
                line: max(anchorStart.line, head.start.line),
                column: max(anchorStart.column, head.start.column)
            )
            return
        }
        start = min(anchorStart, head.start)
        end = max(anchorEnd, head.end)
        if granularity == .character {
            (start, end) = Self.wholeCharacters(start, end, in: reader)
        }
    }

    /// True when no cell is selected.
    public var isEmpty: Bool {
        isRectangular ? start.column == end.column : start == end
    }

    /// The absolute numbers of the lines the selection touches.
    public var lineRange: Range<Int> {
        start.line ..< end.line + 1
    }

    /// The cells to highlight on `line`, or `nil` when none: for a stream, from `start` (on its line) to `end` (on
    /// its line) and whole lines between; for a rectangle, the same columns on every line. Geometry only: use
    /// `columns(onLine:in:)` to widen a rectangle over half-covered wide characters.
    public func columns(onLine line: Int) -> Range<Int>? {
        guard !isEmpty, lineRange.contains(line) else {
            return nil
        }
        if isRectangular {
            return start.column ..< end.column
        }
        let lower = line == start.line ? start.column : 0
        let upper = line == end.line ? end.column : Int.max
        return lower < upper ? lower ..< upper : nil
    }

    /// `columns(onLine:)` clamped to `reader`'s width and widened so a wide character the range covers half of is
    /// included whole (TE-IN-10).
    public func columns(onLine line: Int, in reader: TerminalBufferReader) -> Range<Int>? {
        guard let range = columns(onLine: line), let bufferLine = reader.line(line) else {
            return nil
        }
        let lower = bufferLine.headColumn(of: min(range.lowerBound, reader.columns))
        var upper = min(range.upperBound, reader.columns)
        if upper > 0, upper < reader.columns {
            upper = bufferLine.endColumn(of: upper - 1)
        }
        return lower < upper ? lower ..< upper : nil
    }

    // MARK: Helpers

    /// The span `position` stands for at `granularity`, clamped to `reader`.
    private static func span(
        at position: TerminalTextPosition,
        granularity: TerminalSelectionGranularity,
        in reader: TerminalBufferReader
    ) -> (start: TerminalTextPosition, end: TerminalTextPosition) {
        let range = reader.lineRange
        let line = min(max(position.line, range.lowerBound), max(range.upperBound - 1, range.lowerBound))
        switch granularity {
        case .character:
            let boundary = TerminalTextPosition(line: line, column: min(max(position.column, 0), reader.columns))
            return (boundary, boundary)
        case .word:
            let column = min(max(position.column, 0), max(reader.columns - 1, 0))
            return reader.wordSpan(at: TerminalTextPosition(line: line, column: column))
        case .line:
            return reader.logicalLineSpan(at: line)
        }
    }

    /// `start` and `end` moved out of any wide character they split.
    private static func wholeCharacters(
        _ start: TerminalTextPosition,
        _ end: TerminalTextPosition,
        in reader: TerminalBufferReader
    ) -> (TerminalTextPosition, TerminalTextPosition) {
        var start = start
        var end = end
        if let line = reader.line(start.line), start.column < reader.columns {
            start.column = line.headColumn(of: start.column)
        }
        if let line = reader.line(end.line), end.column > 0, end.column < reader.columns {
            end.column = line.endColumn(of: end.column - 1)
        }
        return (start, end)
    }
}
