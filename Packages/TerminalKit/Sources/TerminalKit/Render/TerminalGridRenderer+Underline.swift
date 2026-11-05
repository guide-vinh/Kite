import CoreGraphics
import TerminalCore

extension TerminalGridRenderer {
    /// The underline of one cell rect in `style` (TE-REN-11): every shape starts at the font's underline position,
    /// is `lineThickness` thick, repeats per cell (so a run of cells reads as one line) and stays inside the row, so
    /// redrawing a neighbour row never leaves part of it behind.
    func drawUnderline(_ style: TerminalUnderlineStyle, in cell: CGRect, color: TerminalRGB, _ context: CGContext) {
        let line = metrics.lineThickness
        switch style {
        case .none:
            return
        case .single:
            fillLine(in: cell, top: metrics.underlineTop, color: color, context)
        case .double:
            let span = line * (TerminalRenderLayout.doubleUnderlineGapLines + TerminalRenderLayout.doubleUnderlineLines)
            let top = min(metrics.underlineTop, metrics.cellHeight - span)
            fillLine(in: cell, top: top, color: color, context)
            fillLine(in: cell, top: top + span - line, color: color, context)
        case .curly:
            strokeCurlyUnderline(in: cell, color: color, context)
        case .dotted:
            fillDottedUnderline(in: cell, color: color, context)
        case .dashed:
            fillDashedUnderline(in: cell, color: color, context)
        }
    }

    /// One wave per cell width, centred on the single underline and kept inside the row.
    private func strokeCurlyUnderline(in cell: CGRect, color: TerminalRGB, _ context: CGContext) {
        let line = metrics.lineThickness
        let amplitude = line * TerminalRenderLayout.curlyUnderlineAmplitudeLines
        let centreY = cell.minY + min(
            metrics.underlineTop + line / 2, metrics.cellHeight - amplitude - line / 2
        )
        let period = metrics.cellWidth
        let path = CGMutablePath()
        path.move(to: CGPoint(x: cell.minX, y: centreY))
        var x = cell.minX
        while x < cell.maxX {
            // Two quadratic halves: their control points sit at twice the amplitude, so each peak is `amplitude`.
            let quarter = period / 4
            path.addQuadCurve(
                to: CGPoint(x: x + 2 * quarter, y: centreY),
                control: CGPoint(x: x + quarter, y: centreY - 2 * amplitude)
            )
            path.addQuadCurve(
                to: CGPoint(x: x + period, y: centreY),
                control: CGPoint(x: x + 3 * quarter, y: centreY + 2 * amplitude)
            )
            x += period
        }
        context.setStrokeColor(cgColor(color))
        context.setLineWidth(line)
        context.setLineCap(.butt)
        context.addPath(path)
        context.strokePath()
    }

    /// Square dots of the line thickness, one line thickness apart, counted from the cell's left edge.
    private func fillDottedUnderline(in cell: CGRect, color: TerminalRGB, _ context: CGContext) {
        let line = metrics.lineThickness
        let period = line * TerminalRenderLayout.dottedUnderlinePeriodLines
        var dots: [CGRect] = []
        var x = cell.minX
        while x < cell.maxX {
            dots.append(CGRect(
                x: x,
                y: cell.minY + metrics.underlineTop,
                width: min(line, cell.maxX - x),
                height: line
            ))
            x += period
        }
        context.setFillColor(cgColor(color))
        context.fill(dots)
    }

    /// One dash per cell, with half a gap on each side so consecutive cells show evenly spaced dashes.
    private func fillDashedUnderline(in cell: CGRect, color: TerminalRGB, _ context: CGContext) {
        let scale = metrics.scale
        let gap = max(
            TerminalCellMetrics.roundToPixel(
                metrics.cellWidth * TerminalRenderLayout.dashedUnderlineGapFraction, scale: scale
            ),
            TerminalCellMetrics.minimumLine(scale)
        )
        let halfGap = TerminalCellMetrics.roundToPixel(gap / 2, scale: scale)
        context.setFillColor(cgColor(color))
        var x = cell.minX
        while x < cell.maxX {
            let dash = CGRect(
                x: x + halfGap, y: cell.minY + metrics.underlineTop,
                width: metrics.cellWidth - gap, height: metrics.lineThickness
            )
            context.fill(dash)
            x += metrics.cellWidth
        }
    }
}
