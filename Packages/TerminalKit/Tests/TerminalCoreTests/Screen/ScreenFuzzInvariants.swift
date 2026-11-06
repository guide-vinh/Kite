@testable import TerminalCore

/// The invariants every screen fuzz input must keep (brief T4 round A item 12 and round B item 9, TE-SCR-13). Each
/// check returns a description of the first violation, or `nil`.
enum ScreenFuzzInvariants {
    /// Runs `steps` on a `columns` × `rows` emulator (sizes and resizes within the limits, so never clamped),
    /// checking the size, the screen, the engine memory bound (T18), the replies and the host state (round B) after
    /// every step; then runs them again
    /// with the byte step that holds byte `splitOffset` (counted over all byte steps) fed in two parts, checks that
    /// screen, and compares the two runs: replies, snapshot bytes and the screen not shown.
    static func check(_ steps: [ScreenFuzzStep], columns: Int, rows: Int, splitOffset: Int) -> String? {
        var unsplit = ScreenFuzzConfiguration.emulator(columns: columns, rows: rows)
        var unsplitReplies: [UInt8] = []
        var expectedSize = (columns: columns, rows: rows)
        for (index, step) in steps.enumerated() {
            apply(step, to: &unsplit, splitAt: nil)
            if case let .resize(newColumns, newRows) = step {
                expectedSize = (newColumns, newRows)
            }
            if unsplit.screen.columns != expectedSize.columns || unsplit.screen.rows != expectedSize.rows {
                return "step \(index) \(step): size \(unsplit.screen.columns)x\(unsplit.screen.rows)"
            }
            if let violation = violation(in: unsplit.screen) ?? EngineMemoryBound.violation(in: unsplit.screen)
                ?? takeReplies(from: &unsplit, into: &unsplitReplies)
                ?? hostViolation(in: &unsplit)
            {
                return "step \(index) \(step): " + violation
            }
        }
        var split = ScreenFuzzConfiguration.emulator(columns: columns, rows: rows)
        var splitReplies: [UInt8] = []
        var offset = splitOffset
        for step in steps {
            apply(step, to: &split, splitAt: offset)
            offset -= step.byteCount
            if let violation = takeReplies(from: &split, into: &splitReplies) {
                return "split: " + violation
            }
        }
        if let violation = violation(in: split.screen) ?? cellStyleViolation(in: split.screen) {
            return "split: " + violation
        }
        guard unsplitReplies == splitReplies else {
            return "split replies differ"
        }
        return cellStyleViolation(in: unsplit.screen) ?? comparisonViolation(unsplit.screen, split.screen)
    }

    /// The two runs must give the same snapshot and screen not shown; then the compaction invariant.
    private static func comparisonViolation(_ unsplit: TerminalScreen, _ split: TerminalScreen) -> String? {
        let unsplitText = TerminalScreenSnapshot.text(of: unsplit, includeScrollback: true)
        let splitText = TerminalScreenSnapshot.text(of: split, includeScrollback: true)
        if Array(unsplitText.utf8) != Array(splitText.utf8) {
            return "split snapshot differs:\n\(unsplitText)---\n\(splitText)"
        }
        guard unsplit.inactiveGrid == split.inactiveGrid else {
            return "split: the screen not shown differs"
        }
        return compactionViolation(in: unsplit)
    }

    /// Applies `step`; a byte step is fed in two parts when `splitAt` falls inside it (`0 ..< count`).
    private static func apply(_ step: ScreenFuzzStep, to emulator: inout TerminalEmulator, splitAt: Int?) {
        switch step {
        case let .bytes(bytes):
            if let splitAt, splitAt >= 0, splitAt < bytes.count {
                emulator.feed(bytes[..<splitAt])
                emulator.feed(bytes[splitAt...])
            } else {
                emulator.feed(bytes)
            }
        case let .resize(columns, rows):
            emulator.resize(columns: columns, rows: rows)
        }
    }

    static func violation(in screen: TerminalScreen) -> String? {
        let columns = screen.columns
        let rows = screen.rows
        guard (1 ... TerminalLimits.maxColumns).contains(columns), (1 ... TerminalLimits.maxRows).contains(rows),
              screen.tabStops.count == columns, screen.dirtyFlags.count == rows
        else {
            return "size \(columns)x\(rows) out of range or per-row/column state not resized"
        }
        guard contains(screen.cursor, columns: columns, rows: rows) else {
            return "cursor \(screen.cursor) outside the grid"
        }
        for saved in [screen.savedCursor, screen.inactiveSavedCursor].compactMap(\.self)
            where !contains(saved.position, columns: columns, rows: rows)
        {
            return "saved cursor \(saved.position) outside the grid"
        }
        guard screen.scrollTop >= 0, screen.scrollBottom < rows,
              screen.scrollTop < screen.scrollBottom || (rows == 1 && screen.scrollTop == 0 && screen.scrollBottom == 0)
        else {
            return "region \(screen.scrollTop)-\(screen.scrollBottom) invalid for \(rows) rows"
        }
        for (name, grid) in [("shown", screen.grid), ("not shown", screen.inactiveGrid)] {
            if let violation = violation(in: grid, columns: columns, rows: rows) {
                return "\(name) screen: " + violation
            }
        }
        return ScreenFuzzInvariants.styleAndScrollbackViolation(in: screen)
    }

    private static func contains(_ position: TerminalCursorPosition, columns: Int, rows: Int) -> Bool {
        position.row >= 0 && position.row < rows && position.column >= 0 && position.column < columns
    }

    private static func violation(in grid: ContiguousArray<TerminalRow>, columns: Int, rows: Int) -> String? {
        guard grid.count == rows else {
            return "\(grid.count) rows, not \(rows)"
        }
        for (index, row) in grid.enumerated() {
            if let violation = violation(in: row, columns: columns) {
                return "row \(index): " + violation
            }
        }
        return nil
    }

    private static func violation(in row: TerminalRow, columns: Int) -> String? {
        guard row.cells.count == columns else {
            return "\(row.cells.count) cells"
        }
        guard row.clusters.count <= columns else {
            return "cluster table holds \(row.clusters.count) entries"
        }
        if row.clusters.contains(where: { $0.count > TerminalLimits.maxScalarsPerCell }) {
            return "cluster over \(TerminalLimits.maxScalarsPerCell) scalars"
        }
        // Wrap padding (brief T13) only on a soft-wrapped row whose last cell is still a default blank.
        if row.hasWrapPadding, !row.isSoftWrapped || row.cells.last?.isDefaultBlank != true {
            return "wrap padding on a row that is not soft-wrapped or whose last cell is not a default blank"
        }
        let cells = row.cells
        for column in cells.indices {
            switch cells[column].width {
            case .wideHead where column + 1 >= columns || cells[column + 1].width != .wideTail:
                return "wide head at \(column) without its tail"
            case .wideTail where column == 0 || cells[column - 1].width != .wideHead:
                return "wide tail at \(column) without its head"
            default:
                continue
            }
        }
        return nil
    }
}
