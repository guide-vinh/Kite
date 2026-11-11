import AppKit

/// The matched bracket pair's boxes: a faint fill with a thin outline behind each of the two brackets, drawn with the
/// background (under the text, over the current-line band).
extension EditorTextView {
    /// The boxes of `pair` in view coordinates (one per bracket that is laid out and not folded away).
    func bracketBoxes(for pair: BracketPair?) -> [NSRect] {
        guard let pair, let layoutManager, let textContainer, let length = textStorage?.length else {
            return []
        }
        return [pair.open, pair.close].compactMap { offset in
            guard offset < length, !isFoldHidden(offset) else {
                return nil
            }
            let glyphs = layoutManager.glyphRange(
                forCharacterRange: NSRange(location: offset, length: 1),
                actualCharacterRange: nil
            )
            let rect = layoutManager.boundingRect(forGlyphRange: glyphs, in: textContainer)
            guard !rect.isEmpty else {
                return nil
            }
            return rect.offsetBy(dx: textContainerOrigin.x, dy: textContainerOrigin.y)
        }
    }

    func drawBracketBoxes(in rect: NSRect) {
        guard let colors = bracketColors else {
            return
        }
        let inset = EditorLayout.bracketBoxLineWidth / 2
        for box in bracketBoxes(for: bracketPair) where box.intersects(rect) {
            let path = NSBezierPath(
                roundedRect: box.insetBy(dx: inset, dy: inset),
                xRadius: EditorLayout.bracketBoxCornerRadius,
                yRadius: EditorLayout.bracketBoxCornerRadius
            )
            colors.fill.setFill()
            path.fill()
            path.lineWidth = EditorLayout.bracketBoxLineWidth
            colors.stroke.setStroke()
            path.stroke()
        }
    }

    /// Redraws where the old pair's and the new pair's boxes are.
    func invalidateBracketBoxes(_ oldPair: BracketPair?) {
        guard oldPair != bracketPair else {
            return
        }
        for box in bracketBoxes(for: oldPair) + bracketBoxes(for: bracketPair) {
            setNeedsDisplay(box)
        }
    }
}
