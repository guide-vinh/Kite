import CoreGraphics
import TerminalCore

extension TerminalGridRenderer {
    /// The selection highlight (brief T11 B, TE-IN-09): the selected cells of each row in `visible`, filled with the
    /// theme's selection colour after the cell backgrounds and before the glyphs. Glyphs keep their own colours
    /// [design choice: no inversion], so the text stays legible in light and dark themes.
    func drawSelection(
        _ state: TerminalSelectionDrawState, rows: [TerminalRenderRow], visible: Range<Int>, in context: CGContext
    ) {
        context.setFillColor(cgColor(colors.selection))
        for index in visible where rows.indices.contains(index) {
            let renderRow = rows[index]
            guard let range = Self.selectedColumns(of: renderRow, in: state) else {
                continue
            }
            context.fill(cellRect(row: renderRow.index, column: range.lowerBound, span: range.count))
        }
    }

    /// The selected cells of `renderRow`, clamped to its width and widened so a wide character whose head or tail
    /// alone is covered is highlighted whole (as `TerminalSelection.columns(onLine:in:)` copies it).
    static func selectedColumns(of renderRow: TerminalRenderRow, in state: TerminalSelectionDrawState) -> Range<Int>? {
        let row = renderRow.row
        guard let range = state.selection.columns(onLine: state.firstLine + renderRow.index) else {
            return nil
        }
        var lower = min(range.lowerBound, row.columns)
        var upper = min(range.upperBound, row.columns)
        if lower > 0, lower < row.columns, row.cells[lower].width == .wideTail {
            lower -= 1
        }
        if upper > 0, upper < row.columns, row.cells[upper].width == .wideTail {
            upper += 1
        }
        return lower < upper ? lower ..< upper : nil
    }
}
