import AppKit
import TerminalCore

/// Scrolling the scrollback viewport without reading and drawing every row on every event (brief KX-07). A wheel,
/// key or knob scroll moves the viewport's offset at once and asks for a display; the next display frame (or the
/// first reader of the drawn rows) applies every scroll since the last one in one go: one snapshot, one shift, one
/// redraw. A net move of fewer lines than the view's height moves the drawn pixels (`shiftBacking`, down toward
/// older lines, up toward the live bottom) and reads and draws only the rows it exposes, plus their neighbours
/// (overflowing diacritics) and the rows at the edge the content left; the rows that stay are reused from the last
/// read. Before, every wheel event read every row from a new snapshot and every display drew the whole view.
///
/// Anything else (from or to the live screen, a jump of a whole view or more, output that arrived since the rows
/// were read) reads every row and redraws the view, as before.
extension TerminalGridView {
    /// The viewport moved from `pending` (its offset and line numbers before this scroll): remembers the first such
    /// state until the next frame draws and asks for that frame. What reads no rows follows at once, as before: the
    /// hovered link (it reads rows only while ⌘ is held), the overlay scroller (brief TS), the failed-command marks
    /// (brief 49 P4), assistive apps and the blinking cursor's overlay.
    func noteViewportScroll(_ pending: TerminalViewportScrollState.Pending) {
        if viewportScroll.pending == nil {
            viewportScroll.pending = pending
        }
        // What the frame hands AppKit either way (`redrawViewport`): the whole view; the backing is marked then.
        invalidateDisplay([bounds])
        refreshLinkHover()
        revealOverlayScroller()
        updateFailureMarks()
        accessibilityValueDidChange()
    }

    /// Applies the scrolls since the last frame: one read of the rows and one redraw for their net move.
    func flushViewportScroll() {
        guard let pending = viewportScroll.pending else {
            return
        }
        viewportScroll.pending = nil
        if viewport.scrollOffset != pending.offset {
            redrawViewport(scrolledFrom: pending.offset, linesBefore: pending.lines)
        }
        followViewportWithNewOutputPill() // KX-05: the read may have taken new line numbers.
    }

    /// Re-reads the rows after the viewport moved from `oldOffset` (with `linesBefore`, the line numbers the rows were
    /// read with) and redraws what the move needs.
    func redrawViewport(scrolledFrom oldOffset: Int, linesBefore: TerminalLineNumbers) {
        let moved = viewport.scrollOffset - oldOffset
        guard reloadViewportRows(movedBy: moved, linesBefore: linesBefore) else {
            invalidate([bounds])
            return
        }
        let rowCount = drawnRows.count
        let exposed = moved > 0 ? 0 ..< moved : rowCount + moved ..< rowCount
        let neighbours = TerminalRenderLayout.neighbourRows
        shiftBacking(by: -moved)
        markBacking(rows: IndexSet(
            integersIn: max(0, exposed.lowerBound - neighbours) ..< min(rowCount, exposed.upperBound + neighbours)
        ))
        invalidateDisplay([bounds])
    }

    /// The rows of the view moved `moved` lines (positive = toward older lines) with nothing else changed: keeps the
    /// rows still shown and reads only the exposed ones. Returns false, after reading every row, when the rows
    /// cannot be kept: the view was or now is at the bottom, the move is a whole view or more, or the screen's line
    /// numbers changed since `linesBefore` (output arrived; the frame that brings it redraws in full anyway).
    private func reloadViewportRows(movedBy moved: Int, linesBefore: TerminalLineNumbers) -> Bool {
        let previous = viewportRows
        let rowCount = linesBefore.rows
        guard moved != 0, abs(moved) < rowCount, previous.count == rowCount, !viewport.isAtBottom else {
            reloadViewportRows()
            return false
        }
        let screen = engine.snapshot()
        viewportScroll.reads += 1
        guard TerminalLineNumbers(screen: screen) == linesBefore else {
            reloadViewportRows()
            return false
        }
        let reader = TerminalBufferReader(screen: screen)
        let top = viewport.topLine
        var rows: [TerminalRenderRow] = []
        rows.reserveCapacity(rowCount)
        for index in 0 ..< rowCount {
            let source = index - moved
            if previous.indices.contains(source) {
                let kept = previous[source]
                rows.append(TerminalRenderRow(index: index, row: kept.row, styles: kept.styles))
            } else if let line = reader.displayRow(top + index) {
                rows.append(TerminalRenderRow(index: index, row: line.row, styles: line.styles))
            }
        }
        guard rows.count == rowCount else {
            reloadViewportRows()
            return false
        }
        viewportRows = rows
        return true
    }

    /// After `frame`, whether a view scrolled up (before and after it) still shows the same lines, all of them in the
    /// scrollback before and after: lines that left the screen do not change, so the rows read are still right and
    /// nothing is drawn (brief KX-07). A full redraw, a cleared scrollback, a moved top line (the cap dropped the
    /// lines in view), a change of height, or a view that shows screen rows reads and draws everything.
    func frameLeavesViewportRows(_ frame: TerminalFrame, before: TerminalViewport) -> Bool {
        let rowCount = viewport.lines.rows
        guard !before.isAtBottom, !viewport.isAtBottom, !frame.changes.needsFullRedraw,
              !frame.changes.scrollbackCleared, viewport.topLine == before.topLine,
              rowCount == before.lines.rows, viewportRows.count == rowCount
        else {
            return false
        }
        let end = viewport.topLine + rowCount
        return end <= before.lines.screenFirstLine && end <= viewport.lines.screenFirstLine
    }
}
