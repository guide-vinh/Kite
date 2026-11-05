import CoreGraphics
import TerminalCore

extension TerminalGridRenderer {
    /// Find highlights (brief T12 B3, TE-IN-12): every match in the visible rows in the find colour at
    /// `TerminalFindLayout.otherMatchOpacity`, the current match at full opacity; drawn like the selection, after the
    /// backgrounds and before the glyphs, so the text keeps its colours.
    func drawFindHighlights(_ overlay: TerminalOverlayDrawState, visible: Range<Int>, in context: CGContext) {
        context.setFillColor(cgColor(overlay.findColor, alpha: TerminalFindLayout.otherMatchOpacity))
        for rect in overlayRects(overlay.findMatches, firstLine: overlay.firstLine, visible: visible) {
            context.fill(rect)
        }
        context.setFillColor(cgColor(overlay.findColor))
        for rect in overlayRects(overlay.currentMatch, firstLine: overlay.firstLine, visible: visible) {
            context.fill(rect)
        }
    }

    /// The current match's text over its opaque highlight, in whichever of the default foreground and background
    /// contrasts more with the find colour [design choice: the glyphs' own colours can be unreadable on the opaque
    /// highlight, e.g. light text on yellow in a dark theme]. The cells are filled again first, covering the glyphs
    /// the normal pass drew there.
    func drawCurrentMatchText(
        _ overlay: TerminalOverlayDrawState, rows: [TerminalRenderRow], visible: Range<Int>, in context: CGContext
    ) {
        guard !overlay.currentMatch.isEmpty else {
            return
        }
        let text = overlay.findColor.contrasting(palette.foreground, palette.background)
        for range in overlay.currentMatch {
            let row = range.lowerBound.line - overlay.firstLine
            let columns = range.lowerBound.column ..< range.upperBound.column
            guard visible.contains(row), rows.indices.contains(row), !columns.isEmpty else {
                continue
            }
            context.setFillColor(cgColor(overlay.findColor))
            context.fill(cellRect(row: row, column: columns.lowerBound, span: columns.count))
            let clamped = columns.clamped(to: 0 ..< rows[row].row.columns)
            drawGlyphs(of: rows[row], columns: clamped, override: text, in: context)
        }
    }

    /// The ⌘-hover link underline (brief T12 B1): a single underline in the default foreground under every visible
    /// cell of the link, at the font's underline position, after the decorations.
    func drawLinkUnderline(_ overlay: TerminalOverlayDrawState, visible: Range<Int>, in context: CGContext) {
        for rect in overlayRects(overlay.link, firstLine: overlay.firstLine, visible: visible) {
            fillLine(in: rect, top: metrics.underlineTop, color: palette.foreground, context)
        }
    }

    /// The cell rects of the parts of `ranges` on the `visible` rows.
    func overlayRects(
        _ ranges: [Range<TerminalTextPosition>], firstLine: Int, visible: Range<Int>
    ) -> [CGRect] {
        ranges.compactMap { range in
            let row = range.lowerBound.line - firstLine
            let span = range.upperBound.column - range.lowerBound.column
            guard visible.contains(row), span > 0 else {
                return nil
            }
            return cellRect(row: row, column: range.lowerBound.column, span: span)
        }
    }
}
