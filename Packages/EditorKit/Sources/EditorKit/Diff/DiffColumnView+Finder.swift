import AppKit

/// The system find bar on the diff text: the same `NSTextFinder` the editor's text view uses (spec §7), with this view
/// as its client. Matches are UTF-16 ranges of `column.text`; a match never spans rows in practice, and one that does
/// reports a rectangle per row.
extension DiffColumnView: @preconcurrency NSTextFinderClient {
    @objc var string: String {
        column.text
    }

    @objc var isSelectable: Bool {
        true
    }

    @objc var isEditable: Bool {
        false
    }

    @objc var allowsMultipleSelection: Bool {
        false
    }

    @objc var firstSelectedRange: NSRange {
        selection
    }

    @objc var selectedRanges: [NSValue] {
        get { [NSValue(range: selection)] }
        set { selection = newValue.first?.rangeValue ?? NSRange(location: 0, length: 0) }
    }

    @objc var visibleCharacterRanges: [NSValue] {
        let rows = geometry.rows(from: visibleRect.minY, to: visibleRect.maxY)
        guard let first = rows.first, let last = rows.last else {
            return []
        }
        let start = column.rowOffsets[first]
        let end = column.rowOffsets[last] + column.rows[last].text.utf16.count
        return [NSValue(range: NSRange(location: start, length: end - start))]
    }

    /// While the bar has the keyboard the finder reports its current match only this way, never as a selection.
    @objc func scrollRangeToVisible(_ range: NSRange) {
        if findMatches.contains(range) {
            selection = range
        }
        let index = column.row(containing: range.location)
        let rect = rects(forCharacterRange: range)?.first?.rectValue
            ?? NSRect(x: 0, y: geometry.top(ofRow: index), width: 1, height: geometry.height(ofRow: index))
        // The find bar covers the top of the clip view.
        let bar = enclosingScrollView?.contentView.contentInsets.top ?? 0
        scrollToVisible(NSRect(x: rect.minX, y: rect.minY - bar, width: rect.width, height: rect.height + bar))
    }

    @objc func contentView(
        at _: Int,
        effectiveCharacterRange outRange: NSRangePointer
    ) -> NSView {
        outRange.pointee = NSRange(location: 0, length: column.length)
        return self
    }

    @objc func rects(forCharacterRange range: NSRange) -> [NSValue]? {
        guard !column.rows.isEmpty else {
            return nil
        }
        let first = column.row(containing: range.location)
        let last = column.row(containing: NSMaxRange(range))
        return (first ... last).compactMap { index in
            matchRect(inRow: index, range: range).map { NSValue(rect: $0) }
        }
    }

    private func matchRect(inRow index: Int, range: NSRange) -> NSRect? {
        let row = column.rows[index]
        let start = column.rowOffsets[index]
        let lower = max(range.location, start) - start
        let upper = min(NSMaxRange(range) - start, row.text.utf16.count)
        guard upper >= lower, row.kind != .filler else {
            return nil
        }
        let line = renderer.line(for: row, at: index)
        let x = row.kind == .hunk ? 0 : codeX
        let from = CTLineGetOffsetForStringIndex(line, lower, nil)
        let to = CTLineGetOffsetForStringIndex(line, upper, nil)
        return NSRect(
            x: x + from, y: geometry.top(ofRow: index), width: to - from, height: geometry.height(ofRow: index)
        )
    }

    override func performTextFinderAction(_ sender: Any?) {
        let tag = (sender as? NSMenuItem)?.tag ?? (sender as? NSControl)?.tag ?? 0
        guard let action = NSTextFinder.Action(rawValue: tag) else {
            return
        }
        textFinder?.performAction(action)
    }

    override func accessibilityValue() -> Any? {
        column.text
    }

    override func accessibilitySelectedText() -> String? {
        selectedText
    }
}
