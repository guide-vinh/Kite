import CoreGraphics
import TerminalCore

extension TerminalBoxPainter {
    /// A rounded corner (`╭ ╮ ╯ ╰`): a quarter circle stroked on the light line's centre, meeting the two cell edges
    /// exactly where the straight light lines of the neighbouring cells lie.
    func strokeArc(
        _ corner: TerminalBoxCorner, in cell: CGRect, _ geometry: TerminalBoxLineGeometry, color: TerminalRGB,
        _ context: CGContext
    ) {
        let centre = CGPoint(
            x: cell.minX + lineCentre(geometry.x), y: cell.minY + lineCentre(geometry.y)
        )
        let horizontalEdge = corner == .downRight || corner == .upRight ? cell.maxX : cell.minX
        let verticalEdge = corner == .downRight || corner == .downLeft ? cell.maxY : cell.minY
        let radius = min(
            centre.x - cell.minX, cell.maxX - centre.x, centre.y - cell.minY, cell.maxY - centre.y
        )
        let path = CGMutablePath()
        path.move(to: CGPoint(x: horizontalEdge, y: centre.y))
        path.addArc(tangent1End: centre, tangent2End: CGPoint(x: centre.x, y: verticalEdge), radius: radius)
        path.addLine(to: CGPoint(x: centre.x, y: verticalEdge))
        stroke(path, color: color, context)
    }

    /// `╱`, `╲` and `╳`: corner-to-corner strokes, extended past the corners and clipped to the cell so the line
    /// reaches the corner the next diagonal continues from.
    func strokeDiagonals(
        rising: Bool, falling: Bool, in cell: CGRect, color: TerminalRGB, _ context: CGContext
    ) {
        context.saveGState()
        defer { context.restoreGState() }
        context.clip(to: cell)
        let overshoot = CGFloat(lightPixels) / scale
        let slope = cell.height / cell.width
        let path = CGMutablePath()
        if rising {
            path.move(to: CGPoint(x: cell.minX - overshoot, y: cell.maxY + overshoot * slope))
            path.addLine(to: CGPoint(x: cell.maxX + overshoot, y: cell.minY - overshoot * slope))
        }
        if falling {
            path.move(to: CGPoint(x: cell.minX - overshoot, y: cell.minY - overshoot * slope))
            path.addLine(to: CGPoint(x: cell.maxX + overshoot, y: cell.maxY + overshoot * slope))
        }
        stroke(path, color: color, context)
    }

    /// The centre of the light line on `axis`, in points from the cell's edge.
    private func lineCentre(_ axis: TerminalBoxAxis) -> CGFloat {
        let band = axis.band(thickness: axis.light)
        return CGFloat(band.lower + band.upper) / 2 / scale
    }

    private func stroke(_ path: CGPath, color: TerminalRGB, _ context: CGContext) {
        context.setStrokeColor(color.cgColor)
        context.setLineWidth(CGFloat(lightPixels) / scale)
        context.setLineCap(.butt)
        context.addPath(path)
        context.strokePath()
    }
}
