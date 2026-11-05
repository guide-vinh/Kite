import AppKit
import TerminalCore

extension TerminalGridView {
    /// Takes one frame, applies it and invalidates what it changed; pauses the link when it was empty. While
    /// synchronized output holds frames the link keeps running, so the frame is published when the program resets
    /// mode 2026 or the hold times out.
    func renderNextFrame() {
        if synchronizedOutputHold.holds(isSynchronized: engine.modes.synchronizedOutput, now: currentTime()) {
            return
        }
        let (frame, lines) = engine.takeFrameAndLines()
        guard !frame.isEmpty else {
            pauseDisplayLink()
            return
        }
        apply(frame)
        followOutput(frame, lines: lines)
    }

    /// Applies a non-empty frame (TE-REN-05): sets DECSCNM drawing, stores its rows, then invalidates each changed row
    /// with its neighbour rows (overflowing diacritics), the old and new cursor rows, or the whole view for a full
    /// redraw or a scroll.
    func apply(_ frame: TerminalFrame) {
        let oldCursorRow = cursor.row
        if frame.isReverseVideo != renderer.isReverseVideo {
            renderer.apply(reverseVideo: frame.isReverseVideo) // DECSCNM; the engine made this a full redraw
        }
        let changed = store(frame)
        var redraw = IndexSet()
        let neighbours = TerminalRenderLayout.neighbourRows
        for row in changed {
            redraw.insert(integersIn: max(0, row - neighbours) ... row + neighbours)
        }
        if frame.cursorChanged {
            redraw.insert(oldCursorRow)
            redraw.insert(cursor.row)
        }
        blink.isCursorVisible = frame.isCursorVisible
        if blink.resetOnOutput() {
            redraw.insert(cursor.row)
        }
        restartBlinkTimer()
        invalidate(frame.redrawsEverything ? [bounds] : rowRects(redraw))
    }

    /// One rect across the view's width per run of consecutive rows in `rowIndices` (rows outside the grid dropped).
    func rowRects(_ rowIndices: IndexSet) -> [CGRect] {
        let inGrid = rowIndices.filteredIndexSet { $0 >= 0 && $0 < rows.count }
        let height = renderer.metrics.cellHeight
        return inGrid.rangeView.map { range in
            CGRect(
                x: 0,
                y: CGFloat(range.lowerBound) * height,
                width: bounds.width,
                height: CGFloat(range.count) * height
            )
        }
    }
}
