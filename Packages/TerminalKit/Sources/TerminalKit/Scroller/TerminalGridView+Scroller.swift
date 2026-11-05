import AppKit

/// The overlay scroller on the own grid view (brief TS). It is a subview over the trailing edge, so the grid keeps
/// computing its columns from the full width; it is attached the first time the viewport reports (the first frame)
/// and found again among the subviews afterwards (an extension cannot add a stored property).
extension TerminalGridView {
    /// The view's overlay scroller, attached on first use.
    var overlayScroller: TerminalOverlayScroller {
        if let existing = subviews.lazy.compactMap({ $0 as? TerminalOverlayScroller }).first {
            return existing
        }
        let scroller = TerminalOverlayScroller()
        scroller.backgroundLuma = { [weak self] in
            self?.renderer.palette.background.luma
        }
        scroller.onKnobMove = { [weak self] position in
            self?.scrollViewport(toScrollerPosition: position)
        }
        scroller.attach(to: self)
        return scroller
    }

    /// Hands the viewport to the scroller without revealing it (output, a screen switch).
    func updateOverlayScroller() {
        overlayScroller.update(.grid(viewport))
    }

    /// The displayed position changed (wheel, keys, find, the knob, input returning to the bottom): update and
    /// reveal the scroller.
    func revealOverlayScroller() {
        updateOverlayScroller()
        overlayScroller.noteScrollActivity()
    }

    /// Scrolls so the view shows what a knob at `position` (0 top … 1 live bottom) stands for.
    func scrollViewport(toScrollerPosition position: Double) {
        scrollViewport(by: TerminalScrollerMetrics.gridScrollDelta(toPosition: position, in: viewport))
    }
}
