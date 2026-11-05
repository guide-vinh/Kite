import AppKit
import TerminalCore

/// The blinking cursor's overlay (brief T17 round B4, TE-PERF-05). While the cursor blinks, the view's own content
/// (backing store or direct drawing) is drawn without the cursor, and `cursorOverlay` shows the cursor's cells (and
/// `TerminalRenderLayout.cursorOverlayMarginColumns` on each side, for glyphs that overflow their cell) as the
/// renderer draws them with the cursor. A blink only shows or hides the overlay. Every redraw of the view goes through
/// `invalidateDisplay(_:)`, which moves the overlay with the cursor and redraws it when its rect changed. When the
/// cursor does not blink (steady style, Reduce Motion, window not key, DECTCEM off) the overlay is hidden and the
/// content draws the cursor as before.
extension TerminalGridView {
    /// The overlay draws the cursor (it blinks); the content does not.
    var isCursorOverlaid: Bool {
        blink.isRunning
    }

    /// The cursor the view's own content draws: none while the overlay draws it.
    var contentCursor: TerminalCursorDrawState? {
        isCursorOverlaid ? nil : drawnCursor
    }

    /// The cursor as the overlay draws it (the "on" half of the blink), where it is drawn; nil when the cursor does
    /// not blink or is below a scrolled-up view.
    var overlayCursor: TerminalCursorDrawState? {
        guard isCursorOverlaid, let row = drawnRow(ofScreenRow: cursor.row) else {
            return nil
        }
        let column = cursor.column + TerminalTextColumns.columns(of: input.markedText)
        return TerminalCursorDrawState(
            position: TerminalCursorPosition(row: row, column: column),
            shape: cursorStyle.shape,
            isHollow: !blink.isWindowKey
        )
    }

    /// Adds the overlay as a subview and connects its drawing to the renderer.
    func installCursorOverlay() {
        cursorOverlay.drawContent = { [weak self] rect, context in
            self?.drawCursorOverlay(rect, in: context)
        }
        addSubview(cursorOverlay)
    }

    /// After `rects` of the view were invalidated: moves the overlay to the cursor, redraws it when it moved or one of
    /// `rects` crosses it, and shows it in the "on" half of the blink only.
    func updateCursorOverlay(invalidated rects: [CGRect]) {
        guard let state = overlayCursor, let frame = cursorOverlayFrame(state) else {
            setCursorOverlayHidden(true)
            return
        }
        if cursorOverlay.frame != frame {
            cursorOverlay.frame = frame
            cursorOverlay.requestRedraw()
        } else if rects.contains(where: { $0.intersects(frame) }) {
            cursorOverlay.requestRedraw()
        }
        showCursorOverlayPhase()
    }

    /// Shows the overlay in the "on" half of a running blink, hides it otherwise.
    func showCursorOverlayPhase() {
        guard overlayCursor != nil else {
            setCursorOverlayHidden(true)
            return
        }
        setCursorOverlayHidden(false)
        cursorOverlay.isPhaseOn = blink.isPhaseOn
    }

    private func setCursorOverlayHidden(_ hidden: Bool) {
        if cursorOverlay.isHidden != hidden {
            cursorOverlay.isHidden = hidden
        }
    }

    /// The cursor's cells in its row, widened by the margin columns, clamped to the row; nil outside the grid.
    private func cursorOverlayFrame(_ state: TerminalCursorDrawState) -> CGRect? {
        let rows = drawnRows
        guard rows.indices.contains(state.position.row) else {
            return nil
        }
        let row = rows[state.position.row].row
        guard row.columns > 0 else {
            return nil
        }
        // The renderer clamps the cursor to the last column the same way.
        let column = min(max(state.position.column, 0), row.columns - 1)
        let span = TerminalGridRenderer.span(of: row.cells[column])
        let margin = TerminalRenderLayout.cursorOverlayMarginColumns
        let first = max(0, column - margin)
        let end = min(row.columns, column + span + margin)
        return renderer.cellRect(row: state.position.row, column: first, span: end - first)
    }

    /// The overlay's pixels: exactly what `draw(_:)` would draw in `rect` with the cursor shown.
    private func drawCursorOverlay(_ rect: CGRect, in context: CGContext) {
        renderer.draw(
            rows: drawnRows, in: context, clip: rect, cursor: overlayCursor, markedText: drawnMarkedText,
            selection: selectionDrawState, overlay: overlayDrawState
        )
    }
}
