import CoreGraphics
import TerminalCore

extension TerminalGridRenderer {
    /// Underline (in the SGR 58 colour or the foreground), strikethrough and overline (in the foreground), at
    /// pixel-aligned positions from the font's metrics (TE-REN-11). Hidden cells draw none. Round A draws every
    /// underline style as a single line; the double/curly/dotted/dashed shapes are round B.
    func drawDecorations(of renderRow: TerminalRenderRow, in context: CGContext) {
        let row = renderRow.row
        for column in row.cells.indices {
            let cell = row.cells[column]
            if case .wideTail = cell.width {
                continue
            }
            let style = renderRow.style(of: cell)
            guard Self.hasDecoration(style) else {
                continue
            }
            let cellColors = cellColors(style)
            let rect = cellRect(row: renderRow.index, column: column, span: Self.span(of: cell))
            if style.underline != .none {
                fillLine(in: rect, top: metrics.underlineTop, color: cellColors.underline, context)
            }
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
        return style.underline != .none || !style.attributes.isDisjoint(with: [.strikethrough, .overline])
    }

    private func fillLine(in cell: CGRect, top: CGFloat, color: TerminalRGB, _ context: CGContext) {
        context.setFillColor(color.cgColor)
        context.fill(CGRect(x: cell.minX, y: cell.minY + top, width: cell.width, height: metrics.lineThickness))
    }
}
