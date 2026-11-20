import CoreGraphics
import CoreText
import TerminalCore

/// Draws terminal rows into any `CGContext` whose user space is flipped (y down, origin at the grid's top left,
/// units in points), for a clip rect (ADR 0031 D6, TE-REN-01/04/07/09/11). `TerminalGridView` runs exactly this code;
/// offscreen tests and performance measurements use it directly.
///
/// Drawing order inside a clip: the default background, then the backgrounds of every row the clip intersects, then
/// the glyphs of those rows and one more row above and below (stacked diacritics overflow their row and are never
/// clipped to it), then underline/strike/overline, then the cursor. The selection and find highlights (T11, T12) sit
/// between the backgrounds and the glyphs; the ⌘-hover link underline (T12) after the decorations.
@MainActor
final class TerminalGridRenderer {
    private(set) var metrics: TerminalCellMetrics
    private(set) var colors: TerminalRenderColors
    /// DECSCNM is set: the default foreground and background are drawn swapped.
    private(set) var isReverseVideo = false
    /// The palette everything is drawn with: `colors.palette`, or its reverse-video form.
    private(set) var palette: TerminalPalette
    private(set) var glyphs: TerminalGlyphCache
    /// Drawn colours of the styles seen during one `draw` call.
    var styleColors: [TerminalStyle: TerminalCellColors] = [:]
    /// The `CGColor` of every colour drawn, kept across draws.
    let colorCache = TerminalColorCache()
    /// Changes whenever fonts, scale, colours or DECSCNM change, so pixels drawn before (the view's backing store)
    /// are known to be stale.
    private(set) var drawingGeneration = 0

    init(fonts: TerminalFontSet, scale: CGFloat, colors: TerminalRenderColors) {
        metrics = TerminalCellMetrics(font: fonts.regular, scale: scale)
        self.colors = colors
        palette = colors.palette
        glyphs = TerminalGlyphCache(fonts: fonts)
    }

    /// New fonts or backing scale: re-measures the cells and starts a new glyph cache.
    func apply(fonts: TerminalFontSet, scale: CGFloat) {
        metrics = TerminalCellMetrics(font: fonts.regular, scale: scale)
        glyphs = TerminalGlyphCache(fonts: fonts)
        drawingGeneration += 1
    }

    func apply(colors: TerminalRenderColors) {
        self.colors = colors
        palette = isReverseVideo ? colors.reverseVideoPalette : colors.palette
        drawingGeneration += 1
    }

    /// Turns DECSCNM drawing on or off.
    func apply(reverseVideo: Bool) {
        isReverseVideo = reverseVideo
        palette = reverseVideo ? colors.reverseVideoPalette : colors.palette
        drawingGeneration += 1
    }

    /// The rect of row `index` across `columns` cells.
    func rowRect(_ index: Int, columns: Int) -> CGRect {
        CGRect(
            x: 0,
            y: CGFloat(index) * metrics.cellHeight,
            width: CGFloat(columns) * metrics.cellWidth,
            height: metrics.cellHeight
        )
    }

    /// The rect of `span` cells starting at `column` of row `row`.
    func cellRect(row: Int, column: Int, span: Int = 1) -> CGRect {
        CGRect(
            x: CGFloat(column) * metrics.cellWidth,
            y: CGFloat(row) * metrics.cellHeight,
            width: CGFloat(span) * metrics.cellWidth,
            height: metrics.cellHeight
        )
    }

    /// The columns whose cells are drawn for `rect` (brief KX-06): the columns it intersects and
    /// `TerminalRenderLayout.clipMarginColumns` more on each side, for glyphs that overflow their cell and wide cells
    /// drawn with their head. Not clamped to a row's width; empty for an empty rect.
    func columnRange(intersecting rect: CGRect) -> Range<Int> {
        guard !rect.isEmpty, metrics.cellWidth > 0 else {
            return 0 ..< 0
        }
        let margin = TerminalRenderLayout.clipMarginColumns
        let first = max(0, Int((rect.minX / metrics.cellWidth).rounded(.down)) - margin)
        let last = max(first, Int((rect.maxX / metrics.cellWidth).rounded(.up)) + margin)
        return first ..< last
    }

    /// The rows of a `rowCount`-row grid that `rect` intersects.
    func rowRange(intersecting rect: CGRect, rowCount: Int) -> Range<Int> {
        guard rowCount > 0, !rect.isEmpty else {
            return 0 ..< 0
        }
        let first = max(0, Int((rect.minY / metrics.cellHeight).rounded(.down)))
        let last = min(rowCount, Int((rect.maxY / metrics.cellHeight).rounded(.up)))
        return first < last ? first ..< last : 0 ..< 0
    }

    /// Draws `rows` (one per screen row, in order) inside `clip`: backgrounds, the selection, find highlights,
    /// glyphs, decorations, the link underline, IME marked text, then the cursor.
    func draw(
        rows: [TerminalRenderRow], in context: CGContext, clip: CGRect, cursor: TerminalCursorDrawState?,
        markedText: TerminalMarkedTextDrawState? = nil, selection: TerminalSelectionDrawState? = nil,
        overlay: TerminalOverlayDrawState? = nil
    ) {
        context.saveGState()
        defer {
            context.restoreGState()
            styleColors.removeAll(keepingCapacity: true)
        }
        context.clip(to: clip)
        context.setFillColor(cgColor(palette.background))
        context.fill(clip)
        let visible = rowRange(intersecting: clip, rowCount: rows.count)
        let columns = columnRange(intersecting: clip)
        guard !visible.isEmpty, !columns.isEmpty else {
            return
        }
        drawUnderGlyphs(
            rows: rows, visible: visible, columns: columns, selection: selection, overlay: overlay, in: context
        )
        drawText(rows: rows, visible: visible, columns: columns, overlay: overlay, in: context)
        if let markedText, visible.contains(markedText.position.row) {
            drawMarkedText(markedText, columns: rows[markedText.position.row].row.columns, in: context)
        }
        if let cursor, visible.contains(cursor.position.row) {
            drawCursor(cursor, rows: rows, in: context)
        }
    }

    /// Backgrounds of the visible rows' `columns`, then the selection and the find highlights over them.
    private func drawUnderGlyphs(
        rows: [TerminalRenderRow], visible: Range<Int>, columns: Range<Int>, selection: TerminalSelectionDrawState?,
        overlay: TerminalOverlayDrawState?, in context: CGContext
    ) {
        for index in visible {
            drawBackgrounds(of: rows[index], columns: columns, in: context)
        }
        if let selection {
            drawSelection(selection, rows: rows, visible: visible, in: context)
        }
        if let overlay {
            drawFindHighlights(overlay, visible: visible, in: context)
        }
    }

    /// Glyphs of `columns` of the visible rows and their neighbours, the current find match's text in a contrasting
    /// colour, decorations, then the ⌘-hover link underline.
    private func drawText(
        rows: [TerminalRenderRow], visible: Range<Int>, columns: Range<Int>, overlay: TerminalOverlayDrawState?,
        in context: CGContext
    ) {
        let neighbours = TerminalRenderLayout.neighbourRows
        for index in max(0, visible.lowerBound - neighbours) ..< min(rows.count, visible.upperBound + neighbours) {
            let row = rows[index]
            drawGlyphs(of: row, columns: columns.clamped(to: 0 ..< row.row.columns), override: nil, in: context)
        }
        if let overlay {
            drawCurrentMatchText(overlay, rows: rows, visible: visible, in: context)
        }
        for index in visible {
            drawDecorations(of: rows[index], columns: columns, in: context)
        }
        if let overlay {
            drawLinkUnderline(overlay, visible: visible, in: context)
        }
    }

    /// The drawn colours of `style` (cached for the current draw).
    func cellColors(_ style: TerminalStyle) -> TerminalCellColors {
        if let cached = styleColors[style] {
            return cached
        }
        let resolved = TerminalCellColors(style: style, palette: palette)
        styleColors[style] = resolved
        return resolved
    }

    /// The style and drawn colours of `cell`, a cell of `renderRow`, through `memo` (one per row pass).
    func resolve(
        _ cell: TerminalCell, of renderRow: TerminalRenderRow, memo: inout TerminalStyleMemo
    ) -> (style: TerminalStyle, colors: TerminalCellColors) {
        if memo.styleID == cell.styleID, let colors = memo.colors {
            return (memo.style, colors)
        }
        let style = renderRow.style(of: cell)
        let colors = cellColors(style)
        memo.store(cell.styleID, style: style, colors: colors)
        return (style, colors)
    }

    /// `rgb` at `alpha` as a (cached) sRGB `CGColor`.
    func cgColor(_ rgb: TerminalRGB, alpha: Double = 1) -> CGColor {
        colorCache.color(rgb, alpha: alpha)
    }

    /// How many cells `cell` covers (2 for a wide head).
    static func span(of cell: TerminalCell) -> Int {
        if case .wideHead = cell.width {
            return TerminalRenderLayout.wideCellSpan
        }
        return 1
    }
}
