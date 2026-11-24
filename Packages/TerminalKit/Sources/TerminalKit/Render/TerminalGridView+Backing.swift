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

    /// The colour space of the window's backing (and so of the layer AppKit draws into); sRGB without a window.
    var backingColorSpace: CGColorSpace {
        window?.colorSpace?.cgColorSpace ?? CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    }

    /// Drops the store, the layer's surfaces and their memory; the next update makes new ones and draws them in full.
    func releaseBackingStore() {
        backing = TerminalBackingState()
        layerBacking = TerminalBackingState()
        layer?.contents = nil
    }

    /// Marks the rows `rects` cross; a rect covering the view marks everything.
    func markBacking(_ rects: [CGRect]) {
        let rowCount = drawnRows.count
        for rect in rects {
            if rect.contains(bounds) {
                backing.markAll()
                layerBacking.markAll()
                return
            }
            markBacking(rows: IndexSet(integersIn: renderer.rowRange(intersecting: rect, rowCount: rowCount)))
        }
    }

    /// Marks `rows` in both stores.
    func markBacking(rows: IndexSet) {
        backing.mark(rows)
        layerBacking.mark(rows)
    }

    /// The drawn content moved up `lines` lines (a scroll of the live screen), or down for a negative `lines` (the
    /// scrollback viewport toward older lines, brief KX-07): the store shifts its pixels before drawing; the rows at
    /// the leading edge are drawn again, because the rows beyond them, whose diacritics overflowed into them,
    /// scrolled away.
    func shiftBacking(by lines: Int) {
        let rowCount = drawnRows.count
        backing.shift(by: lines, rowCount: rowCount)
        layerBacking.shift(by: lines, rowCount: rowCount)
        let edge = min(TerminalRenderLayout.neighbourRows, rowCount)
        markBacking(rows: IndexSet(integersIn: lines > 0 ? 0 ..< edge : rowCount - edge ..< rowCount))
    }

    /// Brings the store up to date and copies `dirtyRect` of it into `context`; false (nothing drawn) when the
    /// store cannot serve `context`, which is then drawn directly.
    func drawFromBackingStore(_ dirtyRect: CGRect, in context: CGContext) -> Bool {
        // After the layer's store failed, `draw(_:)` also serves AppKit's display-list context: never read its
        // bitmap properties.
        guard !backing.layerStoreFailed, let format = backingFormat(for: context),
              let store = backingStore(for: format), let image = store.image()
        else {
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
        backing.lastPath = .backingStore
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

    /// The store in `format` (a new one, drawn in full, when the format changed), brought up to date; nil when
    /// CoreGraphics cannot make it.
    func backingStore(for format: TerminalBackingFormat) -> TerminalBackingStore? {
        guard let store = currentStore(for: format, in: &backing) else {
            return nil
        }
        if !backing.isClean {
            draw(backing.take(), into: store, shiftingFrom: nil)
        }
        return store
    }

    /// `state`'s store in `format`: the current one, or a new one (its spares dropped) marked to be drawn in full. A
    /// renderer change not announced by an invalidation (fonts, colours, DECSCNM) also marks everything.
    func currentStore(
        for format: TerminalBackingFormat, in state: inout TerminalBackingState
    ) -> TerminalBackingStore? {
        if state.store?.format != format {
            state.store = TerminalBackingStore(format: format)
            state.spares = []
            state.markAll()
        }
        if state.rendererGeneration != renderer.drawingGeneration {
            state.rendererGeneration = renderer.drawingGeneration
            state.markAll()
        }
        return state.store
    }

    /// Draws `work` into `target`: everything, or the shift (up, or down when negative) then the marked rows. The
    /// shift moves `source`'s pixels into `target` (a store of the same format), or `target`'s own pixels in place
    /// when `source` is nil. With `copiedPixelRows` (no shift) only those pixel rows of `source` are copied: `target`
    /// already holds the others.
    func draw(
        _ work: TerminalBackingState.Work,
        into target: TerminalBackingStore,
        shiftingFrom source: TerminalBackingStore?,
        copiedPixelRows: [Range<Int>]? = nil
    ) {
        let rowCount = drawnRows.count
        let shiftPixels = CGFloat(work.shift) * renderer.metrics.cellHeight * target.format.scale
        guard !work.full, shiftPixels == shiftPixels.rounded() else {
            render([bounds], into: target)
            backing.lastDrawnRows = IndexSet(integersIn: 0 ..< rowCount)
            return
        }
        if let source, let copiedPixelRows, work.shift == 0 {
            target.copy(from: source, pixelRows: copiedPixelRows)
        } else if let source {
            target.copy(from: source, shiftedUpByPixels: Int(shiftPixels))
        } else {
            target.shiftUp(byPixels: Int(shiftPixels))
        }
        let rows = work.rows.filteredIndexSet { $0 < rowCount }
        render(backingRects(rows, rowCount: rowCount), into: target)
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
