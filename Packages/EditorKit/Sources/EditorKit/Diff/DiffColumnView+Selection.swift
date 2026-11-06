import AppKit

/// Selecting and copying text: a drag selects characters, a double click a word, a triple click a row. Offsets are
/// UTF-16 offsets into `column.text`.
extension DiffColumnView {
    /// The offset in `column.text` nearest `point`.
    func offset(at point: NSPoint) -> Int {
        guard !column.rows.isEmpty else {
            return 0
        }
        let index = geometry.row(at: point.y)
        let row = column.rows[index]
        let x = point.x - (row.kind == .hunk ? 0 : codeX)
        let line = renderer.line(for: row, at: index)
        let inRow = CTLineGetStringIndexForPosition(line, CGPoint(x: max(0, x), y: 0))
        return column.rowOffsets[index] + max(0, min(inRow, row.text.utf16.count))
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        let location = offset(at: convert(event.locationInWindow, from: nil))
        switch event.clickCount {
        case 2: selection = wordRange(at: location)
        case 3...: selection = rowRange(at: location)
        default:
            if event.modifierFlags.contains(.shift) {
                extendSelection(to: location)
            } else {
                selectionAnchor = location
                selection = NSRange(location: location, length: 0)
            }
        }
    }

    override func mouseDragged(with event: NSEvent) {
        autoscroll(with: event)
        extendSelection(to: offset(at: convert(event.locationInWindow, from: nil)))
    }

    private func extendSelection(to location: Int) {
        let lower = min(selectionAnchor, location)
        selection = NSRange(location: lower, length: max(selectionAnchor, location) - lower)
    }

    private func wordRange(at location: Int) -> NSRange {
        let text = NSAttributedString(string: column.text)
        return location < text.length ? text.doubleClick(at: location) : NSRange(location: location, length: 0)
    }

    private func rowRange(at location: Int) -> NSRange {
        let index = column.row(containing: location)
        return NSRange(location: column.rowOffsets[index], length: column.rows[index].text.utf16.count)
    }

    /// Draws the selection's part of the row at `index`.
    func drawSelection(inRow index: Int, rect: NSRect) {
        guard selection.length > 0, !findMatches.contains(selection) else {
            return // The current match has its own plate.
        }
        let row = column.rows[index]
        let start = column.rowOffsets[index]
        let lower = max(selection.location, start)
        let upper = min(NSMaxRange(selection), start + row.text.utf16.count + 1)
        guard upper > lower else {
            return
        }
        let x = row.kind == .hunk ? 0 : codeX
        let line = renderer.line(for: row, at: index)
        let from = x + CTLineGetOffsetForStringIndex(line, lower - start, nil)
        let to = x + CTLineGetOffsetForStringIndex(line, min(upper - start, row.text.utf16.count), nil)
        let reachesEnd = upper > start + row.text.utf16.count
        NSColor(configuration.syntax.selection).setFill()
        let end = reachesEnd ? to + renderer.columnWidth : to
        NSRect(x: from, y: rect.minY, width: end - from, height: rect.height).fill(using: .sourceOver)
    }

    /// The selected text; `nil` without a selection.
    var selectedText: String? {
        guard selection.length > 0 else {
            return nil
        }
        return (column.text as NSString).substring(with: selection)
    }

    @objc func copy(_: Any?) {
        guard let selectedText else {
            return
        }
        let pasteboard = pasteboardProvider()
        pasteboard.clearContents()
        pasteboard.setString(selectedText, forType: .string)
    }

    override func selectAll(_: Any?) {
        selection = NSRange(location: 0, length: column.length)
    }
}
