@testable import TerminalCore

/// The normal screen as one stream for reflow checks (brief T13): the scrollback lines, then the normal grid's rows
/// in stored form (styles and links as values), and the logical lines and cursor positions derived from it.
enum ReflowStream {
    /// One character of a logical line: its scalars, width, style and link (values, not ids).
    struct Cell: Equatable {
        var characters: [Unicode.Scalar]
        var width: TerminalCellWidth
        var style: TerminalStyle
        var link: TerminalHyperlink?

        var isDefaultBlank: Bool {
            characters == [TerminalCell.blankScalar] && width == .narrow && style == .default && link == nil
        }
    }

    /// Scrollback lines, then the normal grid's rows stored as lines; trailing empty lines dropped.
    static func lines(of screen: TerminalScreen) -> [TerminalScrollbackLine] {
        let grid = screen.isAlternateScreenActive ? screen.inactiveGrid : screen.grid
        var lines = (0 ..< screen.scrollbackCount).map { screen.scrollbackLine(at: $0) }
        lines += grid.map { TerminalScrollbackLine(row: $0, styles: screen.styles, links: screen.hyperlinks) }
        while lines.last == TerminalScrollbackLine() {
            lines.removeLast()
        }
        return lines
    }

    /// The logical lines: lines joined while soft-wrapped, padding dropped, trailing default blanks trimmed; trailing
    /// empty logical lines dropped.
    static func logicalLines(of screen: TerminalScreen) -> [[Cell]] {
        var result: [[Cell]] = []
        var current: [Cell] = []
        let all = lines(of: screen)
        for (index, line) in all.enumerated() {
            current += cells(of: line)
            if line.isSoftWrapped, index + 1 < all.count {
                continue
            }
            while current.last?.isDefaultBlank == true {
                current.removeLast()
            }
            result.append(current)
            current = []
        }
        while result.last?.isEmpty == true {
            result.removeLast()
        }
        return result
    }

    /// The (logical line, column offset) of the normal screen's grid position `row`, `column` (a pending wrap counts
    /// one column more), counted in the stream.
    static func logicalPosition(
        of screen: TerminalScreen,
        row: Int,
        column: Int,
        isWrapPending: Bool
    ) -> (line: Int, offset: Int) {
        let all = (0 ..< screen.scrollbackCount).map { screen.scrollbackLine(at: $0) }
            + (screen.isAlternateScreenActive ? screen.inactiveGrid : screen.grid)
            .map { TerminalScrollbackLine(row: $0, styles: screen.styles, links: screen.hyperlinks) }
        let target = screen.scrollbackCount + row
        var line = 0
        var offset = 0
        for index in 0 ..< target {
            if all[index].isSoftWrapped {
                offset += logicalColumns(of: all[index])
            } else {
                line += 1
                offset = 0
            }
        }
        return (line, offset + column + (isWrapPending ? 1 : 0))
    }

    /// The cursor's logical position.
    static func cursorPosition(of screen: TerminalScreen) -> (line: Int, offset: Int) {
        logicalPosition(
            of: screen,
            row: screen.cursor.row,
            column: screen.cursor.column,
            isWrapPending: screen.isWrapPending
        )
    }

    /// The columns a line gives its logical line: its row width less padding when soft-wrapped, else its cells.
    private static func logicalColumns(of line: TerminalScrollbackLine) -> Int {
        line.isSoftWrapped ? Int(line.wrapColumns) - (line.endsWithWrapPadding ? 1 : 0) : line.columns
    }

    private static func cells(of line: TerminalScrollbackLine) -> [Cell] {
        var cells: [Cell] = []
        for column in 0 ..< logicalColumns(of: line) where line.width(at: column) != .wideTail {
            cells.append(Cell(
                characters: line.characters(at: column),
                width: line.width(at: column),
                style: line.style(at: column),
                link: line.hyperlink(at: column)
            ))
        }
        return cells
    }
}
