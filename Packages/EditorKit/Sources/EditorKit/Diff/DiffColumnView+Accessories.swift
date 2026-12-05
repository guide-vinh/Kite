import AppKit

/// The hunk header accessories (`DiffHunkAccessory`): made for the hunk rows on screen only, so their cost does not
/// grow with the hunk count; kept at the visible trailing edge while the column scrolls sideways.
extension DiffColumnView {
    /// Lays out the accessories of the hunk rows on screen and drops the others; the header text is redrawn, since how
    /// much of it fits follows the accessory.
    func layoutAccessories() {
        guard let factory = accessoryFactory else {
            removeAccessories()
            return
        }
        let visible = visibleRect
        let rows = geometry.rows(from: visible.minY, to: visible.maxY)
        var shown = Set<Int>()
        for (index, row) in column.hunkRows.enumerated() where rows.contains(row) {
            guard let accessory = accessories[index] ?? factory(index) else { continue }
            if accessories[index] == nil {
                accessories[index] = accessory
                addSubview(accessory.view)
            }
            place(accessory, row: row)
            shown.insert(index)
        }
        for index in accessories.keys where !shown.contains(index) {
            accessories.removeValue(forKey: index)?.view.removeFromSuperview()
        }
        needsDisplay = true
    }

    func removeAccessories() {
        accessories.values.forEach { $0.view.removeFromSuperview() }
        accessories.removeAll()
    }

    /// The header layout of hunk row `row`; `nil` when no accessory sits on it.
    func headerLayout(ofRow row: Int) -> DiffHunkHeaderLayout? {
        guard let index = column.hunkRows.firstIndex(of: row), let accessory = accessories[index] else {
            return nil
        }
        let line = renderer.line(for: column.rows[row], at: row)
        return DiffHunkHeaderLayout(
            textWidth: CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil)), visibleMaxX: visibleRect.maxX,
            fullWidth: accessory.fullWidth, compactWidth: accessory.compactWidth
        )
    }

    /// `line` cut with an ellipsis to fit `layout`, or as it is when it fits.
    func headerLine(_ line: CTLine, fitting layout: DiffHunkHeaderLayout?) -> CTLine {
        let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        guard let layout, layout.cuts(textWidth: width) else {
            return line
        }
        let ellipsis = CTLineCreateWithAttributedString(NSAttributedString(
            string: Self.ellipsis, attributes: [.font: renderer.hunkFont]
        ))
        // Core Text may overshoot the width it was given by part of a glyph: one retry with the overshoot taken off.
        var limit = Double(layout.textLimit)
        var cut = CTLineCreateTruncatedLine(line, limit, .end, ellipsis) ?? ellipsis
        let overshoot = CTLineGetTypographicBounds(cut, nil, nil, nil) - limit
        if overshoot > 0 {
            limit = max(0, limit - overshoot.rounded(.up))
            cut = CTLineCreateTruncatedLine(line, limit, .end, ellipsis) ?? ellipsis
        }
        return cut
    }

    private func place(_ accessory: any DiffHunkAccessory, row: Int) {
        guard let layout = headerLayout(ofRow: row) else { return }
        if accessory.isCompact != layout.isCompact {
            accessory.isCompact = layout.isCompact
        }
        accessory.view.frame = NSRect(
            x: layout.accessoryX, y: geometry.top(ofRow: row), width: layout.accessoryWidth,
            height: geometry.height(ofRow: row)
        )
    }

    static let ellipsis = "…"
}
