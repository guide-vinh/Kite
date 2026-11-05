import AppKit
import TerminalCore

/// The view's backing store (brief T17 round B2): the renderer draws changed rows into the view's own bitmap, a
/// scroll moves the bitmap's pixels up instead of drawing every row again, and `draw(_:)` copies the bitmap to the
/// screen. Every invalidation marks its rows in the store; a scroll marks only the rows it exposed, the rows that
/// changed, their neighbours (overflowing diacritics, ADR 0031 D6) and the rows whose neighbour above scrolled away.
extension TerminalGridView {
    /// The rows drawn into the backing store by its last update: every row for a full one (read by tests).
    var lastRedrawnRows: IndexSet {
        backing.lastDrawnRows
    }

    /// Drops the store and its memory; the next `draw(_:)` makes a new one and draws it in full.
    func releaseBackingStore() {
        backing.store = nil
        backing.markAll()
    }

    /// Marks the rows `rects` cross; a rect covering the view marks everything.
    func markBacking(_ rects: [CGRect]) {
        let rowCount = drawnRows.count
        for rect in rects {
            if rect.contains(bounds) {
                backing.markAll()
                return
            }
            backing.mark(IndexSet(integersIn: renderer.rowRange(intersecting: rect, rowCount: rowCount)))
        }
    }

    /// The drawn content moved up `lines` lines (a scroll of the live screen): the store shifts its pixels before
    /// drawing; the top rows are drawn again, because the rows above them, whose diacritics overflowed into them,
    /// scrolled away.
    func shiftBacking(by lines: Int) {
        let rowCount = drawnRows.count
        backing.shift(by: lines, rowCount: rowCount)
        backing.mark(IndexSet(integersIn: 0 ..< min(TerminalRenderLayout.neighbourRows, rowCount)))
    }

    /// Brings the store up to date and copies `dirtyRect` of it into `context`; false (nothing drawn) when the
    /// store cannot serve `context`, which is then drawn directly.
    func drawFromBackingStore(_ dirtyRect: CGRect, in context: CGContext) -> Bool {
        guard let format = backingFormat(for: context) else {
            return false
        }
        if backing.store?.format != format {
            backing.store = TerminalBackingStore(format: format)
            backing.markAll()
        }
        guard let store = backing.store else {
            return false
        }
        updateBackingStore(store)
        guard let image = store.image() else {
            return false
        }
        context.saveGState()
        defer { context.restoreGState() }
        context.clip(to: dirtyRect)
        context.setBlendMode(.copy)
        context.interpolationQuality = .none
        // The image's first pixel row is its top; the view's user space is flipped, so flip back for the copy.
        let size = CGSize(
            width: CGFloat(format.pixelWidth) / format.scale, height: CGFloat(format.pixelHeight) / format.scale
        )
        context.translateBy(x: 0, y: size.height)
        context.scaleBy(x: 1, y: -1)
        context.draw(image, in: CGRect(origin: .zero, size: size))
        return true
    }

    /// The store format for `context`, or nil when a store cannot reproduce direct drawing into it pixel for pixel:
    /// a transform (CTM) other than a uniform scale with the origin on a whole pixel, or no RGB colour space.
    func backingFormat(for context: CGContext) -> TerminalBackingFormat? {
        let transform = context.ctm
        let scale = transform.a
        guard scale > 0, transform.b == 0, transform.c == 0, abs(transform.d) == scale,
              transform.tx == transform.tx.rounded(), transform.ty == transform.ty.rounded(),
              let colorSpace = context.colorSpace, colorSpace.model == .rgb
        else {
            return nil
        }
        let isBitmap32 = context.bitsPerPixel == TerminalBackingStore.bitsPerPixel
            && context.bitsPerComponent == TerminalBackingStore.bitsPerComponent
        return TerminalBackingFormat(
            pixelWidth: Int((bounds.width * scale).rounded(.up)),
            pixelHeight: Int((bounds.height * scale).rounded(.up)),
            scale: scale,
            colorSpace: colorSpace,
            bitmapInfo: isBitmap32 ? context.bitmapInfo.rawValue : TerminalRenderLayout.backingBitmapInfo
        )
    }

    /// Draws what the store still has to draw: everything, or the shift and then the marked rows.
    private func updateBackingStore(_ store: TerminalBackingStore) {
        if backing.rendererGeneration != renderer.drawingGeneration {
            backing.rendererGeneration = renderer.drawingGeneration
            backing.markAll()
        }
        guard !backing.isClean else {
            return
        }
        let work = backing.take()
        let rowCount = drawnRows.count
        let shiftPixels = CGFloat(work.shift) * renderer.metrics.cellHeight * store.format.scale
        guard !work.full, shiftPixels == shiftPixels.rounded() else {
            render([bounds], into: store)
            backing.lastDrawnRows = IndexSet(integersIn: 0 ..< rowCount)
            return
        }
        store.shiftUp(byPixels: Int(shiftPixels))
        let rows = work.rows.filteredIndexSet { $0 < rowCount }
        render(backingRects(rows, rowCount: rowCount), into: store)
        backing.lastDrawnRows = rows
    }

    /// One rect per run of `rows`, across the view; a run ending at the last row reaches the bottom of the view, so
    /// the strip below the grid (where the last row's glyphs may overflow) is drawn with it.
    private func backingRects(_ rows: IndexSet, rowCount: Int) -> [CGRect] {
        let height = renderer.metrics.cellHeight
        return rows.rangeView.map { range in
            let top = CGFloat(range.lowerBound) * height
            let bottom = range.upperBound >= rowCount ? max(bounds.maxY, top) : CGFloat(range.upperBound) * height
            return CGRect(x: 0, y: top, width: bounds.width, height: bottom - top)
        }
    }

    /// The renderer's drawing of `rects`, as `draw(_:)` would draw them directly, into the store.
    private func render(_ rects: [CGRect], into store: TerminalBackingStore) {
        let rows = drawnRows, cursor = contentCursor, markedText = drawnMarkedText
        let selection = selectionDrawState, overlay = overlayDrawState
        for rect in rects {
            renderer.draw(
                rows: rows, in: store.context, clip: rect, cursor: cursor, markedText: markedText,
                selection: selection, overlay: overlay
            )
        }
    }
}
