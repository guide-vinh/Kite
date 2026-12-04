import AppKit

/// The full-width band behind the insertion line. Not drawn while a non-empty selection exists [design choice: the
/// selection highlight already shows where the user is, and a band would tint selected text differently].
extension EditorTextView {
    /// The band for the insertion line in view coordinates (all wrapped fragments of the line), or `nil`.
    func currentLineBand() -> NSRect? {
        let selection = selectedRange()
        guard currentLineColor != nil, selection.length == 0,
              let layoutManager, let textContainer, let storage = textStorage
        else {
            return nil
        }
        let line = Self.lineRange(for: NSRange(location: selection.location, length: 0), in: storage.mutableString)
        let fragment: NSRect
        if line.length == 0 {
            fragment = layoutManager.extraLineFragmentRect
        } else {
            let glyphs = layoutManager.glyphRange(forCharacterRange: line, actualCharacterRange: nil)
            let first = layoutManager.lineFragmentRect(forGlyphAt: glyphs.location, effectiveRange: nil)
            let last = layoutManager.lineFragmentRect(forGlyphAt: NSMaxRange(glyphs) - 1, effectiveRange: nil)
            fragment = first.union(last)
        }
        guard !fragment.isEmpty, textContainer.layoutManager === layoutManager else {
            return nil
        }
        return NSRect(
            x: bounds.minX,
            y: fragment.minY + textContainerOrigin.y,
            width: bounds.width,
            height: fragment.height
        )
    }

    func drawCurrentLine(in rect: NSRect) {
        guard let color = currentLineColor, let band = currentLineBand(), band.intersects(rect) else {
            return
        }
        color.setFill()
        band.intersection(rect).fill(using: .sourceOver)
    }

    /// Redraws the old and the new band after the selection moved.
    func invalidateCurrentLine() {
        setNeedsDisplay(currentLineRect)
        currentLineRect = currentLineBand() ?? .zero
        setNeedsDisplay(currentLineRect)
    }

    /// Before each draw pass: redraws the stored and the real band when they differ. With non-contiguous layout the
    /// band asked for when the selection moved can sit on an estimated line position that layout later corrects (or
    /// a wrap, an edit or a width change moves the line); the band is drawn where layout really puts it, so the
    /// stored rect must follow, or the next selection change clears the wrong rect and the drawn band stays behind.
    func reconcileCurrentLine() {
        let band = currentLineBand() ?? .zero
        guard band != currentLineRect else {
            return
        }
        setNeedsDisplay(currentLineRect)
        currentLineRect = band
        setNeedsDisplay(currentLineRect)
    }
}
