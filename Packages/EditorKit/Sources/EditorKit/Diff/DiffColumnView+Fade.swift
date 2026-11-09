import AppKit

/// The fade over a row cut at the pane's trailing edge (git spec, Diff section). Drawn only: the text, its offsets,
/// selection and copy never see it.
extension DiffColumnView {
    /// The fade's rect for the row at `index`, or `nil` when the row is not cut (fillers have no text to cut).
    func fadeFrame(ofRow index: Int) -> NSRect? {
        let row = column.rows[index]
        guard row.kind != .filler else {
            return nil
        }
        let line = renderer.line(for: row, at: index)
        return fadeFrame(line: line, x: row.kind == .hunk ? 0 : codeX, rowIndex: index)
    }

    /// Where the row at `index` ends.
    func lineEnd(ofRow index: Int) -> CGFloat {
        let row = column.rows[index]
        let line = renderer.line(for: row, at: index)
        return (row.kind == .hunk ? 0 : codeX) + CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
    }

    func drawFade(ofRow index: Int, line: CTLine, x: CGFloat, rect _: NSRect) {
        guard let frame = fadeFrame(line: line, x: x, rowIndex: index) else {
            return
        }
        var layers = [NSColor(configuration.syntax.background)]
        if let band = DiffRowColors.band(of: column.rows[index].kind, colors: configuration.colors) {
            layers.append(NSColor(band))
        }
        DiffRowFade.draw(in: frame, layers: layers)
    }

    /// Sideways scrolling or a new width moves the edge the fades sit at: what is on screen must be drawn again.
    func trailingEdgeMayHaveMoved() {
        let edge = visibleRect.maxX
        guard edge != fadeEdge else {
            return
        }
        fadeEdge = edge
        needsDisplay = true
    }

    private func fadeFrame(line: CTLine, x: CGFloat, rowIndex index: Int) -> NSRect? {
        DiffRowFade.frame(
            lineEnd: x + CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil)),
            visibleMaxX: visibleRect.maxX,
            rowMinY: geometry.top(ofRow: index),
            rowHeight: geometry.height(ofRow: index)
        )
    }
}
