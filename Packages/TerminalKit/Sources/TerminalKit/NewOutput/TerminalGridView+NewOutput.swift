import AppKit

/// The "new output below" pill on Kite's own terminal view (brief KX-05). The state (`TerminalNewOutputIndicator`)
/// takes each frame in `followOutput`, after the viewport took the frame's line numbers, and each viewport move
/// (`scrollViewport`, `scrollViewportToBottom`, the per-frame scroll flush of KX-07). It reads only the frame's
/// changed row numbers, never a snapshot, and touches the pill only when the state flips, so streaming output costs
/// no redraw. A click returns to live through `moveViewport(.bottom)`, as ⌘End does.
extension TerminalGridView {
    /// Adds the (hidden) pill; called from `init`, before the overlay scroller is attached on the first frame, so the
    /// scroller stays the topmost subview.
    func installNewOutputPill() {
        newOutputPill.reduceMotion = reduceMotion
        newOutputPill.onPress = { [weak self] in
            self?.returnToLiveFromPill()
        }
        addSubview(newOutputPill)
        transfer.onHintVisibilityChange = { [weak self] in
            self?.placeNewOutputPill()
        }
    }

    /// The pill is shown (read by tests).
    var isNewOutputPillShown: Bool {
        !newOutputPill.isHidden
    }

    /// After `frame`, with `wasAtBottom` the viewport's state before it: shows the pill when the frame changed a row
    /// below a scrolled-up view, hides it at the bottom.
    func noteNewOutput(_ frame: TerminalFrame, wasAtBottom: Bool) {
        guard !newOutput.isShown, !wasAtBottom, !viewport.isAtBottom else {
            followViewportWithNewOutputPill()
            return
        }
        let changedRows = frame.redrawsEverything
            ? IndexSet(integersIn: 0 ..< frame.rows)
            : IndexSet(frame.renderRows.map(\.index))
        let addedLines = frame.changes.scrolledUp > 0
        if newOutput.noteOutput(
            changedRows: changedRows, addedLines: addedLines, wasAtBottom: wasAtBottom, viewport: viewport
        ) {
            applyNewOutputState()
        }
    }

    /// The viewport moved: hides the pill once the view is at the bottom.
    func followViewportWithNewOutputPill() {
        if newOutput.follow(viewport) {
            applyNewOutputState()
        }
    }

    /// Places the pill at the bottom centre, above the image paste hint while that shows, clear of the scroller.
    func placeNewOutputPill() {
        let hint = transfer.isHintShown ? transfer.hintView.frame : nil
        let scrollerWidth = NSScroller.scrollerWidth(for: .regular, scrollerStyle: .overlay)
        newOutputPill.place(in: bounds, above: hint, sideInset: scrollerWidth)
    }

    /// The pill's click: back to live, as ⌘End (the terminal keeps the keyboard focus: the pill never takes it).
    func returnToLiveFromPill() {
        _ = moveViewport(.bottom) // False only when already live; the pill hides either way.
        followViewportWithNewOutputPill()
    }

    private func applyNewOutputState() {
        if newOutput.isShown {
            placeNewOutputPill()
        }
        newOutputPill.setShown(newOutput.isShown)
    }
}
