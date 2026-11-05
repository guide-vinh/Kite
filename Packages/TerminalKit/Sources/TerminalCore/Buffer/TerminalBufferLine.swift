import Foundation

/// One line of a `TerminalBufferReader` (brief T11 A2): a screen row or a scrollback line, read per column.
///
/// Every line reads as `columns` cells: a scrollback line's columns past its stored cells read as default blanks.
/// A wide character is a `.wideHead` cell followed by a `.wideTail` cell; the tail reads as a blank.
public struct TerminalBufferLine: Sendable, Equatable {
    private enum Source: Sendable, Equatable {
        case screen(TerminalRow, links: TerminalHyperlinkTable)
        case scrollback(TerminalScrollbackLine)
    }

    private let source: Source
    /// The number of cells (the screen's width).
    public let columns: Int

    /// A screen row (its width is the screen's); `links` resolves its cells' link ids.
    init(row: TerminalRow, links: TerminalHyperlinkTable) {
        source = .screen(row, links: links)
        columns = row.columns
    }

    /// A scrollback line read at the screen's width `columns`.
    init(scrollbackLine: TerminalScrollbackLine, columns: Int) {
        source = .scrollback(scrollbackLine)
        self.columns = columns
    }

    /// True when the text continues on the next line because autowrap moved the cursor there.
    public var isSoftWrapped: Bool {
        switch source {
        case let .screen(row, _): row.isSoftWrapped
        case let .scrollback(line): line.isSoftWrapped
        }
    }

    /// True when the last cell is wrap padding: a blank left because a wide character did not fit there and went to
    /// the next line. It is not part of the text (copy and word selection skip it).
    public var endsWithWrapPadding: Bool {
        switch source {
        case let .screen(row, _): row.isSoftWrapped && row.hasWrapPadding
        case let .scrollback(line): line.endsWithWrapPadding
        }
    }

    /// The end of the columns that hold text: `columns`, less the wrap padding cell.
    public var textEnd: Int {
        endsWithWrapPadding ? max(columns - 1, 0) : columns
    }

    /// The scalars of the cell at `column`: its character or whole cluster; a blank for a wide tail, past the stored
    /// cells or outside `0 ..< columns`.
    public func characters(at column: Int) -> [Unicode.Scalar] {
        guard column >= 0, column < columns else {
            return [TerminalCell.blankScalar]
        }
        switch source {
        case let .screen(row, _): return row.characters(at: column)
        case let .scrollback(line): return line.characters(at: column)
        }
    }

    /// The width of the cell at `column`; narrow outside `0 ..< columns` and past the stored cells.
    public func width(at column: Int) -> TerminalCellWidth {
        guard column >= 0, column < columns else {
            return .narrow
        }
        switch source {
        case let .screen(row, _): return row.cells[column].width
        case let .scrollback(line): return line.width(at: column)
        }
    }

    /// The OSC 8 link of the character that covers `column` (brief T12 A1): resolved through the screen's link table
    /// for a screen row, from the line's link runs for a scrollback line; `nil` without one or outside
    /// `0 ..< columns`. A wide tail reads its head's link.
    public func hyperlink(at column: Int) -> TerminalHyperlink? {
        guard column >= 0, column < columns else {
            return nil
        }
        let head = headColumn(of: column)
        switch source {
        case let .screen(row, links): return links.link(for: row.cells[head].linkID)
        case let .scrollback(line): return line.hyperlink(at: head)
        }
    }

    /// The column of the character that covers `column`: the head's column for a wide tail, else `column`.
    public func headColumn(of column: Int) -> Int {
        if case .wideTail = width(at: column), column > 0 {
            return column - 1
        }
        return column
    }

    /// The column after the character that covers `column`: two past a wide head, one past anything else (never
    /// past `columns` for a column inside the line).
    public func endColumn(of column: Int) -> Int {
        let head = headColumn(of: column)
        if case .wideHead = width(at: head) {
            return min(head + UnicodeWidth.wide, columns)
        }
        return head + UnicodeWidth.narrow
    }
}
