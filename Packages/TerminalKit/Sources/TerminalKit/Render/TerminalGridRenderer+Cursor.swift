import CoreGraphics
import TerminalCore

extension TerminalGridRenderer {
    /// The cursor (TE-REN-09) in the theme's cursor colour: a filled block with the glyph under it redrawn in the
    /// background colour, an underline, or a bar; an outline of the cell for every shape when `isHollow`. A cursor on
    /// a wide character covers both cells.
    func drawCursor(_ cursor: TerminalCursorDrawState, rows: [TerminalRenderRow], in context: CGContext) {
        guard rows.indices.contains(cursor.position.row) else {
            return
        }
        let renderRow = rows[cursor.position.row]
        guard renderRow.row.columns > 0 else {
            return
        }
        let column = min(max(cursor.position.column, 0), renderRow.row.columns - 1)
        let span = Self.span(of: renderRow.row.cells[column])
        let rect = cellRect(row: cursor.position.row, column: column, span: span)
        context.setFillColor(colors.cursor.cgColor)
        if cursor.isHollow {
            // Four pixel-aligned edges as rects (no anti-aliased stroke).
            let line = metrics.lineThickness
            context.fill([
                CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: line),
                CGRect(x: rect.minX, y: rect.maxY - line, width: rect.width, height: line),
                CGRect(x: rect.minX, y: rect.minY, width: line, height: rect.height),
                CGRect(x: rect.maxX - line, y: rect.minY, width: line, height: rect.height),
            ])
            return
        }
        switch cursor.shape {
        case .block:
            context.fill(rect)
            let background = colors.palette.background
            drawGlyphs(of: renderRow, columns: column ..< column + span, override: background, in: context)
        case .underline:
            let height = cursorThickness(rect.height * TerminalRenderLayout.underlineCursorHeightFraction)
            context.fill(CGRect(x: rect.minX, y: rect.maxY - height, width: rect.width, height: height))
        case .bar:
            let width = cursorThickness(metrics.cellWidth * TerminalRenderLayout.barCursorWidthFraction)
            context.fill(CGRect(x: rect.minX, y: rect.minY, width: width, height: rect.height))
        }
    }

    /// `value` rounded to device pixels, at least the thinnest line.
    private func cursorThickness(_ value: CGFloat) -> CGFloat {
        max(
            TerminalCellMetrics.roundToPixel(value, scale: metrics.scale),
            TerminalCellMetrics.minimumLine(metrics.scale)
        )
    }
}
