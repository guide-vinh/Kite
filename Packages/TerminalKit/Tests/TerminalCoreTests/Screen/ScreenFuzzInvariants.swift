@testable import TerminalCore

/// The invariants every screen fuzz input must keep (brief T4 round A item 12, TE-SCR-13). Each check returns a
/// description of the first violation, or `nil`.
enum ScreenFuzzInvariants {
    /// Feeds `input` unsplit and split into two feeds at `splitOffset`, checks both screens, then compares their
    /// snapshot bytes.
    static func check(_ input: [UInt8], columns: Int, rows: Int, splitOffset: Int) -> String? {
        var unsplit = TerminalEmulator(columns: columns, rows: rows)
        unsplit.feed(input)
        if let violation = violation(in: unsplit.screen, columns: columns, rows: rows) {
            return "unsplit: " + violation
        }
        var split = TerminalEmulator(columns: columns, rows: rows)
        split.feed(input[..<splitOffset])
        if let violation = violation(in: split.screen, columns: columns, rows: rows) {
            return "first feed: " + violation
        }
        split.feed(input[splitOffset...])
        if let violation = violation(in: split.screen, columns: columns, rows: rows) {
            return "split: " + violation
        }
        let unsplitText = TerminalScreenSnapshot.text(of: unsplit.screen)
        let splitText = TerminalScreenSnapshot.text(of: split.screen)
        if Array(unsplitText.utf8) != Array(splitText.utf8) {
            return "split snapshot differs:\n\(unsplitText)---\n\(splitText)"
        }
        return nil
    }

    static func violation(in screen: TerminalScreen, columns: Int, rows: Int) -> String? {
        guard screen.columns == columns, screen.rows == rows, screen.grid.count == rows else {
            return "grid is not \(columns)x\(rows)"
        }
        let cursor = screen.cursor
        guard cursor.row >= 0, cursor.row < rows, cursor.column >= 0, cursor.column < columns else {
            return "cursor \(cursor) outside the grid"
        }
        for (index, row) in screen.grid.enumerated() {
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
