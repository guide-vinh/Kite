import AppKit

/// Keyboard: the App's key commands first (⌥↓ / ⌥↑, ⌃Tab), then the system's scrolling keys. There is no caret, so ↑↓
/// and the page keys scroll, and Tab / ⇧Tab move to the next / previous control.
extension DiffColumnView {
    override func keyDown(with event: NSEvent) {
        if performKeyCommand(for: event) {
            return
        }
        interpretKeyEvents([event])
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if window?.firstResponder === self, performKeyCommand(for: event) {
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    /// Runs the first key command matching `event`; returns whether one did.
    func performKeyCommand(for event: NSEvent) -> Bool {
        guard let command = keyCommands.first(where: { $0.matches(event) }) else {
            return false
        }
        command.action()
        return true
    }

    /// Typing goes nowhere: the view is read-only.
    override func doCommand(by selector: Selector) {
        if responds(to: selector) {
            super.doCommand(by: selector)
        }
    }

    /// Tab and ⇧Tab move the keyboard to the next or previous control, as in any read-only view (AUDIT3 KB1: the
    /// diff kept the keyboard for good).
    override func insertTab(_: Any?) {
        window?.selectNextKeyView(self)
    }

    override func insertBacktab(_: Any?) {
        window?.selectPreviousKeyView(self)
    }

    override func moveDown(_: Any?) {
        scrollBy(rows: DiffLimits.arrowKeyRows)
    }

    override func moveUp(_: Any?) {
        scrollBy(rows: -DiffLimits.arrowKeyRows)
    }

    override func scrollPageDown(_: Any?) {
        scrollBy(points: visibleRect.height)
    }

    override func scrollPageUp(_: Any?) {
        scrollBy(points: -visibleRect.height)
    }

    override func pageDown(_ sender: Any?) {
        scrollPageDown(sender)
    }

    override func pageUp(_ sender: Any?) {
        scrollPageUp(sender)
    }

    override func scrollToBeginningOfDocument(_: Any?) {
        scrollBy(points: -bounds.height)
    }

    override func scrollToEndOfDocument(_: Any?) {
        scrollBy(points: bounds.height)
    }

    private func scrollBy(rows: Int) {
        scrollBy(points: CGFloat(rows) * CGFloat(configuration.metrics.rowHeight))
    }

    private func scrollBy(points: CGFloat) {
        guard let clip = enclosingScrollView?.contentView else {
            return
        }
        let top = -clip.contentInsets.top
        let limit = max(top, bounds.height - clip.bounds.height)
        let y = min(max(top, clip.bounds.origin.y + points), limit)
        clip.scroll(to: NSPoint(x: clip.bounds.origin.x, y: y))
        enclosingScrollView?.reflectScrolledClipView(clip)
    }
}
