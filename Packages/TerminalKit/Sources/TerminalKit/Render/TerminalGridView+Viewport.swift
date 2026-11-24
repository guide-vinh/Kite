import AppKit
import TerminalCore

/// The scrollback viewport of the own terminal view (brief T11 B, TE-IN-08): at the bottom the view draws the live
/// rows taken from frames (the existing path); scrolled up it draws rows read from an engine snapshot, re-read on
/// every frame. The cursor and IME marked text move down with the screen and are not drawn below the view.
extension TerminalGridView {
    /// The rows `draw(_:)` draws (after any scroll still waiting for its frame, `+ViewportScroll`).
    var drawnRows: [TerminalRenderRow] {
        flushViewportScroll()
        return viewport.isAtBottom ? rows : viewportRows
    }

    /// The cursor where it is drawn, or nil when it is hidden or below a scrolled-up view.
    var drawnCursor: TerminalCursorDrawState? {
        guard let state = cursorDrawState, let row = viewport.viewRow(ofScreenRow: state.position.row) else {
            return nil
        }
        let position = TerminalCursorPosition(row: row, column: state.position.column)
        return TerminalCursorDrawState(position: position, shape: state.shape, isHollow: state.isHollow)
    }

    /// The marked text where it is drawn, or nil when there is none or it is below a scrolled-up view.
    var drawnMarkedText: TerminalMarkedTextDrawState? {
        guard let state = markedTextDrawState, let row = viewport.viewRow(ofScreenRow: state.position.row) else {
            return nil
        }
        return TerminalMarkedTextDrawState(
            text: state.text, position: TerminalCursorPosition(row: row, column: state.position.column)
        )
    }

    /// The selection to draw, with the absolute line of the view's first row.
    var selectionDrawState: TerminalSelectionDrawState? {
        selection.map { TerminalSelectionDrawState(selection: $0, firstLine: viewport.topLine) }
    }

    /// The view row where screen row `row` is drawn, or nil below the view.
    func drawnRow(ofScreenRow row: Int) -> Int? {
        viewport.viewRow(ofScreenRow: row)
    }

    /// After a frame (with the line numbers and, with a selection, the screen of the same state): the viewport
    /// follows or keeps its top line, a selection whose text the frame changed is dropped (`+SelectionKeeping`, KE-A),
    /// and a scrolled-up view re-reads and redraws its rows. Then the ⌘-hover link is looked up again and an open find
    /// bar searches again (debounced; T12).
    func followOutput(_ frame: TerminalFrame, lines: TerminalLineNumbers, screen: TerminalScreen?) {
        flushViewportScroll()
        let before = viewport
        viewport.update(lines)
        var redrawAll = false
        if !frameKeepsSelection(frame, screen: screen) {
            selection = nil
            redrawAll = true
            accessibilitySelectionDidChange()
        }
        if !viewport.isAtBottom || !before.isAtBottom, !frameLeavesViewportRows(frame, before: before) {
            reloadViewportRows()
            redrawAll = true
        }
        if redrawAll {
            invalidate([bounds])
        }
        refreshLinkHover()
        findOutputDidChange()
        updateOverlayScroller()
        updateFailureMarks() // Brief 49 P4.
        noteNewOutput(frame, wasAtBottom: before.isAtBottom) // KX-05.
        // The frame's invalidation ran before the viewport took this frame's lines (the first frame sets them).
        updateCursorOverlay(invalidated: lastInvalidatedRects)
    }

    /// Scrolls the viewport `count` lines (positive = toward older lines). The offset moves now; the rows are read
    /// and redrawn once per display frame, a short scroll by moving the drawn pixels (`+ViewportScroll`, KX-07).
    func scrollViewport(by count: Int) {
        let pending = TerminalViewportScrollState.Pending(offset: viewport.scrollOffset, lines: viewport.lines)
        guard viewport.scroll(by: count) else {
            return
        }
        noteViewportScroll(pending)
        followViewportWithNewOutputPill() // KX-05: the offset moved now; the rows follow on the next frame.
    }

    /// Returns to the live screen (input with `scrollsToBottomOnInput`); redraws when the view was scrolled up.
    func scrollViewportToBottom() {
        flushViewportScroll()
        guard viewport.scrollToBottom() else {
            return
        }
        reloadViewportRows()
        invalidate([bounds])
        refreshLinkHover()
        revealOverlayScroller()
        updateFailureMarks() // Brief 49 P4.
        accessibilityValueDidChange()
        followViewportWithNewOutputPill() // KX-05.
    }

    /// Reads the rows of a scrolled-up view from a fresh snapshot (whose numbers the viewport takes first, so the
    /// top line stays put); empties them at the bottom.
    func reloadViewportRows() {
        guard !viewport.isAtBottom else {
            viewportRows = []
            return
        }
        let screen = engine.snapshot()
        viewportScroll.reads += 1
        viewport.update(TerminalLineNumbers(screen: screen))
        guard !viewport.isAtBottom else {
            viewportRows = []
            return
        }
        let reader = TerminalBufferReader(screen: screen)
        let top = viewport.topLine
        viewportRows = (0 ..< viewport.lines.rows).compactMap { index in
            reader.displayRow(top + index).map { TerminalRenderRow(index: index, row: $0.row, styles: $0.styles) }
        }
    }
}
