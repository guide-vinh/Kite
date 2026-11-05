@testable import TerminalCore

/// What must hold after a reflowing resize of `ReflowContentGenerator` output (brief T13): wrap padding only where a
/// wide character follows (or the next row was erased), blank unwrapped rows below the cursor, and the same logical
/// text and cursor position as before. Each check returns a description of the first violation, or `nil`.
enum ReflowFuzzInvariants {
    /// The screen invariants, then padding and the rows below the cursor.
    static func structureViolation(in screen: TerminalScreen) -> String? {
        if let violation = ScreenFuzzInvariants.violation(in: screen) {
            return violation
        }
        // A row after padding starts with a wide character, or was erased (blank): `CSI 2J` clears the row that
        // held the wide character but not the mark of the line above it in the scrollback (T4 decision 5).
        let lines = (0 ..< screen.scrollbackCount).map { screen.scrollbackLine(at: $0) }
        let rows = screen.grid
        let followers = lines.dropFirst().map { ($0.width(at: 0), $0.columns == 0) }
            + rows.map { ($0.cells[0].width, $0.cells.allSatisfy(\.isDefaultBlank)) }
        for (index, line) in lines.enumerated()
            where line.endsWithWrapPadding && followers[index].0 != .wideHead && !followers[index].1
        {
            return "scrollback line \(index) has padding but the next row starts without a wide character"
        }
        for (index, row) in rows.enumerated() where row.hasWrapPadding {
            let next = index + 1 < rows.count ? rows[index + 1] : nil
            guard row.isSoftWrapped, let next,
                  next.cells[0].width == .wideHead || next.cells.allSatisfy(\.isDefaultBlank)
            else {
                return "row \(index) has padding but no wide character follows"
            }
        }
        guard !rows[screen.cursor.row].isSoftWrapped else {
            return "the cursor's row \(screen.cursor.row) is soft-wrapped"
        }
        for index in screen.cursor.row + 1 ..< rows.count
            where rows[index].isSoftWrapped || !rows[index].cells.allSatisfy(\.isDefaultBlank)
        {
            return "row \(index) below the cursor is not a blank unwrapped row"
        }
        return nil
    }

    /// The logical lines and the cursor's logical position must equal `expected`.
    static func textViolation(
        in screen: TerminalScreen,
        expected: (lines: [[ReflowStream.Cell]], cursor: (line: Int, offset: Int))
    ) -> String? {
        let lines = ReflowStream.logicalLines(of: screen)
        guard lines == expected.lines else {
            return "logical text differs: \(lines.count) lines, expected \(expected.lines.count)"
        }
        let cursor = ReflowStream.cursorPosition(of: screen)
        guard cursor == expected.cursor else {
            return "cursor at logical \(cursor), expected \(expected.cursor)"
        }
        return nil
    }

    /// True when the later of the cursor's row and the last row with content is the last row (fix round 2's "full").
    static func isScreenFull(_ screen: TerminalScreen) -> Bool {
        let lastContentRow = screen.grid.lastIndex { row in !row.cells.allSatisfy(\.isDefaultBlank) } ?? 0
        return max(screen.cursor.row, lastContentRow) == screen.rows - 1
    }

    /// The logical lines wholly in the scrollback: its lines that end a logical line (not soft-wrapped).
    static func completeScrollbackLines(of screen: TerminalScreen) -> Int {
        (0 ..< screen.scrollbackCount).count { !screen.scrollbackLine(at: $0).isSoftWrapped }
    }
}
