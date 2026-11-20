import Foundation

/// What the view's backing store still has to draw (brief T17 round B2): everything, or a shift up by some lines
/// followed by a set of rows. Rows are view rows. Marks accumulate until `draw(_:)` brings the store up to date, so
/// frames that come faster than the screen is drawn are folded into one update.
struct TerminalBackingState {
    /// The store, made on the first `updateLayer()` (the surface shown) or `draw(_:)` into a context it can serve;
    /// dropped when the view leaves its window.
    var store: TerminalBackingStore?
    /// The layer's other surfaces (round B5), oldest shown first: an update copies `store` into one of them (shifted
    /// for a scroll), draws the marked rows there and shows it, so a surface the window server is reading is never
    /// written. At most `TerminalKitLimits.maxLayerSurfaces - 1`.
    var spares: [TerminalBackingStore] = []
    /// The rows the layer's recent updates drew, so an update copies only what its surface lacks (brief T17-mem).
    var copyHistory = TerminalLayerCopyHistory(capacity: TerminalKitLimits.maxLayerSurfaces)
    /// `TerminalGridRenderer.drawingGeneration` when the store was last drawn: a renderer change not announced by an
    /// invalidation (fonts, colours, DECSCNM) redraws everything.
    var rendererGeneration: Int?
    /// The rows drawn into the store by its last update (every row for a full one); read by tests.
    var lastDrawnRows = IndexSet()
    /// The rows of the shown surface the last layer update copied (brief T17-mem); nil when it copied the whole
    /// surface or drew every row. Read by tests.
    var lastCopiedRows: IndexSet?
    /// How the view's pixels last reached the screen or a snapshot; read by tests.
    var lastPath: TerminalDrawPath?
    /// The store for the layer could not be made: the view falls back to AppKit drawing it through `draw(_:)`.
    var layerStoreFailed = false
    /// Every row must be drawn (a new store, a theme or font change, a full frame).
    private(set) var needsFull = true
    /// Lines the drawn pixels must move up (down when negative) before `dirtyRows` are drawn.
    private(set) var pendingShift = 0
    /// Rows to draw after the shift, in the coordinates after it.
    private(set) var dirtyRows = IndexSet()

    /// Nothing to draw.
    var isClean: Bool {
        !needsFull && pendingShift == 0 && dirtyRows.isEmpty
    }

    mutating func markAll() {
        needsFull = true
        pendingShift = 0
        dirtyRows = IndexSet()
    }

    mutating func mark(_ rows: IndexSet) {
        if !needsFull {
            dirtyRows.formUnion(rows)
        }
    }

    /// The content moved up `lines` lines (down for a negative `lines`, a scrollback viewport scrolled toward older
    /// lines, brief KX-07): rows already marked move with it (those pushed off an edge are dropped; the caller marks
    /// the rows a shift exposes). A pending shift of `rowCount` lines or more either way leaves nothing to keep, so
    /// everything is drawn.
    mutating func shift(by lines: Int, rowCount: Int) {
        guard !needsFull, lines != 0 else {
            return
        }
        guard abs(lines) < rowCount, abs(pendingShift + lines) < rowCount else {
            markAll()
            return
        }
        pendingShift += lines
        var shifted = IndexSet()
        for row in dirtyRows where row - lines >= 0 && row - lines < rowCount {
            shifted.insert(row - lines)
        }
        dirtyRows = shifted
    }

    /// What a store update has to draw: everything, or a shift up by `shift` lines (down when negative) followed by
    /// `rows`.
    typealias Work = (full: Bool, shift: Int, rows: IndexSet)

    /// The work to do now; resets to clean.
    mutating func take() -> Work {
        defer {
            needsFull = false
            pendingShift = 0
            dirtyRows = IndexSet()
        }
        return (needsFull, pendingShift, dirtyRows)
    }
}
