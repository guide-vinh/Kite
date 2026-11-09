import AppKit

/// Where a row's trailing fade goes: only a row whose text reaches past the pane's trailing edge has one, so a row that
/// fits, or one scrolled to its end, has none.
enum DiffRowFade {
    /// The fade's rect at the pane's trailing edge, or `nil` when the row's text ends inside the pane.
    static func frame(lineEnd: CGFloat, visibleMaxX: CGFloat, rowMinY: CGFloat, rowHeight: CGFloat) -> NSRect? {
        guard lineEnd > visibleMaxX else {
            return nil
        }
        let width = EditorLayout.diffCutRowFadeWidth
        return NSRect(x: visibleMaxX - width, y: rowMinY, width: width, height: rowHeight)
    }

    /// Fades through each of `layers` (the row's own background, bottom first): the last point shows what the row
    /// shows where it has no text.
    static func draw(in frame: NSRect, layers: [NSColor]) {
        for color in layers {
            NSGradient(starting: color.withAlphaComponent(0), ending: color)?.draw(in: frame, angle: 0)
        }
    }
}
