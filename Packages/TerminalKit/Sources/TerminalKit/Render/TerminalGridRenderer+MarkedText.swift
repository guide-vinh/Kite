import CoreGraphics
import CoreText
import TerminalCore

extension TerminalGridRenderer {
    /// IME marked text (TE-REN-10, ADR 0031 D6): drawn inline from its start cell over the cells it covers, in the
    /// theme's default background and foreground with the regular face, one character (grapheme cluster) per cell
    /// (two for a wide one, centred), with a single underline under its full width. Anything past the grid's right
    /// edge (`columns`) is clipped. Glyphs may overflow the row vertically (stacked diacritics), like row text.
    func drawMarkedText(_ marked: TerminalMarkedTextDrawState, columns: Int, in context: CGContext) {
        let start = marked.position.column
        let span = TerminalTextColumns.columns(of: marked.text)
        guard span > 0, start >= 0, start < columns else {
            return
        }
        let rect = cellRect(row: marked.position.row, column: start, span: min(span, columns - start))
        context.saveGState()
        defer { context.restoreGState() }
        // Clip only at the left and right: vertical overflow of diacritics stays visible.
        let overflow = CGFloat(TerminalRenderLayout.neighbourRows) * metrics.cellHeight
        context.clip(to: rect.insetBy(dx: 0, dy: -overflow))
        context.setFillColor(colors.palette.background.cgColor)
        context.fill(rect)
        drawMarkedGlyphs(marked, in: context)
        fillLine(in: rect, top: metrics.underlineTop, color: colors.palette.foreground, context)
    }

    /// Each character of the marked text as a shaped line at its cell, in the default foreground.
    private func drawMarkedGlyphs(_ marked: TerminalMarkedTextDrawState, in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        // Local glyph space: origin on the row's baseline, y up, so CoreText draws upright in the flipped context.
        context.translateBy(x: 0, y: CGFloat(marked.position.row) * metrics.cellHeight + metrics.baseline)
        context.scaleBy(x: 1, y: -1)
        context.textMatrix = .identity
        context.setFillColor(colors.palette.foreground.cgColor)
        var column = marked.position.column
        for character in marked.text {
            let span = TerminalTextColumns.columns(of: character)
            let line = glyphs.line(for: String(character), face: .regular)
            let lineWidth = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
            let width = CGFloat(span) * metrics.cellWidth
            let originX = CGFloat(column) * metrics.cellWidth
            context.textPosition = CGPoint(x: span > 1 ? originX + (width - lineWidth) / 2 : originX, y: 0)
            CTLineDraw(line, context)
            column += span
        }
    }
}
