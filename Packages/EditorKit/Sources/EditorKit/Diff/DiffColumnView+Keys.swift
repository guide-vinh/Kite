import AppKit

/// Keyboard: the App's key commands first (⌥↓ / ⌥↑, ⌃Tab), then the system's scrolling keys. There is no caret, so ↑↓
/// and the page keys scroll.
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

    override func becomeFirstResponder() -> Bool {
        let accepted = super.becomeFirstResponder()
        firstResponderChanged?()
        return accepted
    }

    override func resignFirstResponder() -> Bool {
        let accepted = super.resignFirstResponder()
        DispatchQueue.main.async { [weak self] in
            self?.firstResponderChanged?() // After the window's first responder changed.
        }
        return accepted
    }
}
