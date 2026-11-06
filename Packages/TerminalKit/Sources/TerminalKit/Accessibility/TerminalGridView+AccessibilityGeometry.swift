import AppKit

/// Screen geometry of the accessibility text (brief T15). Computed only from the view's bounds, the renderer's cell
/// metrics (the ones `rowRange(intersecting:rowCount:)` uses) and the window's coordinate conversion; never from the
/// layer, its surfaces or the backing scale, so a view that released its surfaces off screen answers the same.
extension TerminalGridView {
    /// The element's frame: the view's bounds on the screen.
    override func accessibilityFrame() -> NSRect {
        guard let window else {
            return .zero
        }
        return window.convertToScreen(convert(bounds, to: nil))
    }

    /// The screen rect around the cells of `range`: one rect per row it touches, joined.
    override func accessibilityFrame(for range: NSRange) -> NSRect {
        guard let window, let textRange = TerminalAccessibilityRange.range(range) else {
            return .zero
        }
        let rects = accessibilityText.cellSpans(for: textRange).map { span in
            cellRect(row: span.row, columns: span.columns)
        }
        guard let first = rects.first else {
            return .zero
        }
        let joined = rects.dropFirst().reduce(first) { $0.union($1) }
        return window.convertToScreen(convert(joined, to: nil))
    }

    /// The character under the screen point `point`, or an empty range at its line's end right of the text.
    override func accessibilityRange(for point: NSPoint) -> NSRange {
        guard let window else {
            return NSRange(location: NSNotFound, length: 0)
        }
        let local = convert(window.convertPoint(fromScreen: point), from: nil)
        let metrics = renderer.metrics
        let text = accessibilityText
        let row = min(max(Int((local.y / metrics.cellHeight).rounded(.down)), 0), max(text.lines.count - 1, 0))
        let column = max(Int((local.x / metrics.cellWidth).rounded(.down)), 0)
        let range = text.characterRange(row: row, column: column)
        return NSRange(location: range.lowerBound, length: range.count)
    }

    /// The rect of `columns` on view row `row`, in view coordinates (flipped: row 0 at the top).
    func cellRect(row: Int, columns: Range<Int>) -> CGRect {
        let metrics = renderer.metrics
        return CGRect(
            x: CGFloat(columns.lowerBound) * metrics.cellWidth,
            y: CGFloat(row) * metrics.cellHeight,
            width: CGFloat(columns.count) * metrics.cellWidth,
            height: metrics.cellHeight
        )
    }
}
