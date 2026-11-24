import CoreGraphics
import TerminalCore

extension TerminalGridRenderer {
    /// Underline in its style (in the SGR 58 colour or the foreground), strikethrough and overline (in the
    /// foreground), at pixel-aligned positions from the font's metrics, inside the row (TE-REN-11). Hidden cells draw
    /// none. Blink (SGR 5/6) is drawn steady. Only `columns` (clamped to the row) are drawn.
    func drawDecorations(of renderRow: TerminalRenderRow, columns: Range<Int>, in context: CGContext) {
        let row = renderRow.row
        var memo = TerminalStyleMemo()
        for column in row.cells.indices.clamped(to: columns) {
            let cell = row.cells[column]
            if case .wideTail = cell.width {
                continue
            }
            let (style, cellColors) = resolve(cell, of: renderRow, memo: &memo)
            guard Self.hasDecoration(style) else {
                continue
            }
            let rect = cellRect(row: renderRow.index, column: column, span: Self.span(of: cell))
            drawUnderline(style.underline, in: rect, color: cellColors.underline, context)
            if style.attributes.contains(.strikethrough) {
                fillLine(in: rect, top: metrics.strikethroughTop, color: cellColors.foreground, context)
            }
            if style.attributes.contains(.overline) {
                fillLine(in: rect, top: 0, color: cellColors.foreground, context)
            }
        }
    }

    private static func hasDecoration(_ style: TerminalStyle) -> Bool {
        guard !style.attributes.contains(.hidden) else {
            return false
        }
        return style.underline != .none || !style.attributes.isDisjoint(with: lineAttributes)
    }

    /// The attributes drawn as a line over the text (built once: a literal per cell cost an array per call).
    private static let lineAttributes: TerminalStyleAttributes = [.strikethrough, .overline]

    func fillLine(in cell: CGRect, top: CGFloat, color: TerminalRGB, _ context: CGContext) {
        context.setFillColor(cgColor(color))
        context.fill(CGRect(x: cell.minX, y: cell.minY + top, width: cell.width, height: metrics.lineThickness))
    }
}
