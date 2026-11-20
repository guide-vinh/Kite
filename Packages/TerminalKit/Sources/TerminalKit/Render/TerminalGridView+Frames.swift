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
        let taken = engine.takeFrame(withScreen: selection != nil)
        let frame = taken.frame
        guard !frame.isEmpty else {
            pauseDisplayLink()
            return
        }
        apply(frame)
        followOutput(frame, lines: taken.lines, screen: taken.screen)
        accessibilityDidTake(frame, lines: taken.lines)
    }

    /// Applies a non-empty frame (TE-REN-05): sets DECSCNM drawing, stores its rows, then invalidates each changed row
    /// with its neighbour rows (overflowing diacritics), the old and new cursor rows, or the whole view for a full
    /// redraw. A scroll of the live screen shifts the drawn pixels (round B2): only the rows it exposed, the changed
    /// rows and their neighbours, the top rows and the cursor rows are drawn again, then the whole view is copied.
    func apply(_ frame: TerminalFrame) {
        let oldCursorRow = cursor.row
        if frame.isReverseVideo != renderer.isReverseVideo {
            renderer.apply(reverseVideo: frame.isReverseVideo) // DECSCNM; the engine made this a full redraw
        }
        // Scrolled up, the view draws scrollback rows that `followOutput` re-reads and redraws in full.
        let shift = viewport.isAtBottom ? frame.shiftedLines : 0
        let changed = store(frame)
        var redraw = IndexSet()
        let neighbours = TerminalRenderLayout.neighbourRows
        for row in changed {
            redraw.insert(integersIn: max(0, row - neighbours) ... row + neighbours)
        }
        if shift > 0 {
            // The cursor's pixels moved up with the text, wherever the cursor is now.
            if oldCursorRow >= shift {
                redraw.insert(oldCursorRow - shift)
            }
            redraw.insert(cursor.row)
        } else if frame.cursorChanged {
            redraw.insert(oldCursorRow)
            redraw.insert(cursor.row)
        }
        blink.isCursorVisible = frame.isCursorVisible
        if blink.resetOnOutput() {
            redraw.insert(cursor.row)
        }
        restartBlinkTimer()
        invalidate(frame, shift: shift, rows: redraw)
    }

    /// The frame's invalidation: the whole view, a shift and its rows, or the changed rows. Nothing while the view is
    /// scrolled up: it shows scrollback rows, and `followOutput` redraws them when the frame changed what is in view
    /// (brief KX-07; before, a scrolled-up view drew the live screen's changed rows, or everything, every frame).
    private func invalidate(_ frame: TerminalFrame, shift: Int, rows redraw: IndexSet) {
        guard viewport.isAtBottom else {
            return
        }
        if frame.redrawsEverything {
            invalidate([bounds])
        } else if shift > 0 {
            shiftBacking(by: shift)
            markBacking(rows: redraw.filteredIndexSet { $0 >= 0 && $0 < rows.count })
            invalidateDisplay([bounds])
        } else {
            invalidate(rowRects(redraw))
        }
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

    /// `rows` after the screen scrolled up `lines` lines, re-indexed: row `i` holds what row `i + lines` held. The
    /// bottom `lines` rows hold the rows that left the top until the frame's dirty rows replace them (a scroll marks
    /// every row it exposes dirty, and the engine sends every dirty row).
    static func rows(_ rows: [TerminalRenderRow], shiftedUpBy lines: Int) -> [TerminalRenderRow] {
        guard lines > 0, lines < rows.count else {
            return rows
        }
        return rows.indices.map { index in
            let source = rows[(index + lines) % rows.count]
            return TerminalRenderRow(index: index, row: source.row, styles: source.styles)
        }
    }
}
