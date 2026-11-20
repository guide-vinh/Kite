import CoreGraphics
import CoreText
import TerminalCore

extension TerminalGridRenderer {
    /// Fills the cells of `columns` (clamped to the row) whose drawn background is not the default one, merging
    /// neighbours of the same colour.
    func drawBackgrounds(of renderRow: TerminalRenderRow, columns: Range<Int>, in context: CGContext) {
        let cells = renderRow.row.cells
        let drawn = cells.indices.clamped(to: columns)
        let defaultBackground = palette.background
        var runStart = drawn.lowerBound
        var runColor: TerminalRGB?
        func flush(upTo end: Int) {
            guard let color = runColor, end > runStart else {
                return
            }
            context.setFillColor(cgColor(color))
            context.fill(cellRect(row: renderRow.index, column: runStart, span: end - runStart))
        }
        var memo = TerminalStyleMemo()
        for column in drawn {
            let cell = cells[column]
            if case .wideTail = cell.width, column > 0 {
                continue // painted with its head
            }
            let background = resolve(cell, of: renderRow, memo: &memo).colors.background
            let color: TerminalRGB? = background == defaultBackground ? nil : background
            if color != runColor {
                flush(upTo: column)
                runStart = column
                runColor = color
            }
        }
        flush(upTo: drawn.upperBound)
    }

    /// Draws the glyphs of `columns` of a row at exact `column × cellWidth` positions (TE-REN-01), in each cell's
    /// drawn foreground or in `override` (the glyph under a block cursor). Hidden cells and blanks draw nothing.
    /// Box-drawing and block-element characters are drawn as paths after the row's text (TE-REN-03).
    func drawGlyphs(
        of renderRow: TerminalRenderRow, columns: Range<Int>, override: TerminalRGB?, in context: CGContext
    ) {
        let boxes = drawText(of: renderRow, columns: columns, override: override, in: context)
        guard !boxes.isEmpty else {
            return
        }
        let painter = TerminalBoxPainter(metrics: metrics)
        for box in boxes {
            let cell = cellRect(row: renderRow.index, column: box.column, span: box.span)
            painter.draw(box.shape, in: cell, color: box.color, colors: colorCache, context: context)
        }
    }

    /// The text of `columns` of a row; returns the box-drawing cells it skipped, for `drawGlyphs` to draw as paths.
    private func drawText(
        of renderRow: TerminalRenderRow, columns: Range<Int>, override: TerminalRGB?, in context: CGContext
    ) -> [TerminalBoxCell] {
        context.saveGState()
        defer { context.restoreGState() }
        enterGlyphSpace(ofRow: renderRow.index, in: context)
        var batch = TerminalGlyphBatch()
        var boxes: [TerminalBoxCell] = []
        var memo = TerminalStyleMemo()
        let row = renderRow.row
        for column in columns where column < row.columns {
            let cell = row.cells[column]
            // Tails are drawn with their head; a blank draws nothing in any style.
            guard cell.width != .wideTail, cell.scalar != TerminalCell.blankScalar else {
                continue
            }
            let (style, colors) = resolve(cell, of: renderRow, memo: &memo)
            guard !style.attributes.contains(.hidden) else {
                continue
            }
            let color = override ?? colors.foreground
            let face = glyphs.fonts.face(for: style.attributes)
            let span = Self.span(of: cell)
            let originX = CGFloat(column) * metrics.cellWidth
            // A cluster that composes to one scalar (NFD Vietnamese) draws as that scalar, like its NFC form.
            let cluster = cell.scalar == nil ? row.text(of: cell) : nil
            guard let scalar = cell.scalar ?? cluster.flatMap(glyphs.composedScalar(of:)) else {
                batch.flush(in: context, colors: colorCache)
                let width = CGFloat(span) * metrics.cellWidth
                drawCluster(cluster ?? "", face: face, originX: originX, width: width, color: color, context)
                continue
            }
            if let shape = TerminalBoxDrawingTable.shape(for: scalar) {
                boxes.append(TerminalBoxCell(column: column, span: span, shape: shape, color: color))
            } else if scalar != TerminalCell.blankScalar, let glyph = glyphs.glyph(for: scalar, face: face) {
                let x = span > 1 ? originX + (CGFloat(span) * metrics.cellWidth - glyph.advance) / 2 : originX
                batch.add(glyph, at: CGPoint(x: x, y: 0), color: color, in: context, colors: colorCache)
            }
        }
        batch.flush(in: context, colors: colorCache)
        return boxes
    }

    /// Local glyph space: origin on the row's baseline, y up, so CoreText draws upright in the flipped context.
    private func enterGlyphSpace(ofRow index: Int, in context: CGContext) {
        context.translateBy(x: 0, y: CGFloat(index) * metrics.cellHeight + metrics.baseline)
        context.scaleBy(x: 1, y: -1)
        context.textMatrix = .identity
    }

    /// A multi-scalar cluster, shaped as one line at its cell's origin (centred over a wide cell).
    private func drawCluster(
        _ text: String, face: TerminalFontFace, originX: CGFloat, width: CGFloat, color: TerminalRGB,
        _ context: CGContext
    ) {
        let line = glyphs.line(for: text, face: face)
        let lineWidth = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        let x = width > metrics.cellWidth ? originX + (width - lineWidth) / 2 : originX
        context.setFillColor(cgColor(color))
        context.textPosition = CGPoint(x: x, y: 0)
        CTLineDraw(line, context)
        // `CTFontDrawGlyphs` positions are in text space: put the text origin back for the glyphs that follow.
        context.textPosition = .zero
    }
}
