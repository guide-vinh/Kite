import CoreGraphics
import CoreText
import TerminalCore

extension TerminalGridRenderer {
    /// Fills the cells whose drawn background is not the default one, merging neighbours of the same colour.
    func drawBackgrounds(of renderRow: TerminalRenderRow, in context: CGContext) {
        let cells = renderRow.row.cells
        let defaultBackground = colors.palette.background
        var runStart = 0
        var runColor: TerminalRGB?
        func flush(upTo end: Int) {
            guard let color = runColor, end > runStart else {
                return
            }
            context.setFillColor(color.cgColor)
            context.fill(cellRect(row: renderRow.index, column: runStart, span: end - runStart))
        }
        for column in cells.indices {
            let cell = cells[column]
            if case .wideTail = cell.width, column > 0 {
                continue // painted with its head
            }
            let background = cellColors(renderRow.style(of: cell)).background
            let color: TerminalRGB? = background == defaultBackground ? nil : background
            if color != runColor {
                flush(upTo: column)
                runStart = column
                runColor = color
            }
        }
        flush(upTo: cells.count)
    }

    /// Draws the glyphs of `columns` of a row at exact `column × cellWidth` positions (TE-REN-01), in each cell's
    /// drawn foreground or in `override` (the glyph under a block cursor). Hidden cells and blanks draw nothing.
    func drawGlyphs(
        of renderRow: TerminalRenderRow, columns: Range<Int>, override: TerminalRGB?, in context: CGContext
    ) {
        context.saveGState()
        defer { context.restoreGState() }
        // Local glyph space: origin on this row's baseline, y up, so CoreText draws upright in the flipped context.
        context.translateBy(x: 0, y: CGFloat(renderRow.index) * metrics.cellHeight + metrics.baseline)
        context.scaleBy(x: 1, y: -1)
        context.textMatrix = .identity
        var batch = TerminalGlyphBatch()
        let row = renderRow.row
        for column in columns where column < row.columns {
            let cell = row.cells[column]
            if case .wideTail = cell.width {
                continue
            }
            let style = renderRow.style(of: cell)
            guard !style.attributes.contains(.hidden) else {
                continue
            }
            let color = override ?? cellColors(style).foreground
            let face = glyphs.fonts.face(for: style.attributes)
            let cellWidth = CGFloat(Self.span(of: cell)) * metrics.cellWidth
            let originX = CGFloat(column) * metrics.cellWidth
            if let scalar = cell.scalar {
                guard scalar != TerminalCell.blankScalar, let glyph = glyphs.glyph(for: scalar, face: face) else {
                    continue
                }
                let x = Self.span(of: cell) > 1 ? originX + (cellWidth - glyph.advance) / 2 : originX
                batch.add(glyph, at: CGPoint(x: x, y: 0), color: color, in: context)
            } else {
                batch.flush(in: context)
                drawCluster(row.text(of: cell), face: face, originX: originX, width: cellWidth, color: color, context)
            }
        }
        batch.flush(in: context)
    }

    /// A multi-scalar cluster, shaped as one line at its cell's origin (centred over a wide cell).
    private func drawCluster(
        _ text: String, face: TerminalFontFace, originX: CGFloat, width: CGFloat, color: TerminalRGB,
        _ context: CGContext
    ) {
        let line = glyphs.line(for: text, face: face)
        let lineWidth = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        let x = width > metrics.cellWidth ? originX + (width - lineWidth) / 2 : originX
        context.setFillColor(color.cgColor)
        context.textPosition = CGPoint(x: x, y: 0)
        CTLineDraw(line, context)
        // `CTFontDrawGlyphs` positions are in text space: put the text origin back for the glyphs that follow.
        context.textPosition = .zero
    }
}
