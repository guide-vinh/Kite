import AppKit

/// Keeps the line at the top of the viewport in place across a configuration change (a font size change from View >
/// Bigger / Smaller or Settings, but also tab width, wrapping or colors): every change re-applies the text's
/// attributes, which lays the text out again, and AppKit alone does not keep the scroll position on a long document.
/// Afterwards the text is scrolled so the same line is at the top edge again; the offset into that line is scaled by
/// the font size change.
extension EditorController {
    /// The viewport's top edge in text terms; `nil` before the editor has a size.
    func scrollAnchor() -> EditorScrollAnchor? {
        let clipView = scrollView.contentView
        guard clipView.bounds.height > 0, let layoutManager = textView.layoutManager,
              let container = textView.textContainer
        else {
            return nil
        }
        let edge = max(0, clipView.bounds.minY - textView.textContainerOrigin.y)
        let glyph = layoutManager.glyphIndex(for: NSPoint(x: 0, y: edge), in: container)
        let line = buffer.lineIndex.line(containing: layoutManager.characterIndexForGlyph(at: glyph))
        guard let top = lineTop(ofLine: line) else {
            return nil
        }
        return EditorScrollAnchor(line: line, offset: max(0, clipView.bounds.minY - top))
    }

    /// The 0-based line at the top edge of the viewport; `nil` before the editor has a size.
    func topVisibleLine() -> Int? {
        scrollAnchor()?.line
    }

    /// Scrolls vertically so `line` (0-based) starts at the top edge of the viewport (as far as the text allows);
    /// the horizontal position is kept.
    func scrollToTop(ofLine line: Int) {
        restore(EditorScrollAnchor(line: line, offset: 0), offsetScale: 1)
    }

    /// Scrolls vertically back to `anchor`, its offset multiplied by `offsetScale` (new font size / old font size).
    func restore(_ anchor: EditorScrollAnchor, offsetScale: CGFloat) {
        let clipView = scrollView.contentView
        guard let layoutManager = textView.layoutManager, let container = textView.textContainer,
              let top = lineTop(ofLine: anchor.line)
        else {
            return
        }
        let y = top + anchor.offset * offsetScale
        layoutManager.ensureLayout(
            forBoundingRect: NSRect(x: 0, y: 0, width: container.size.width, height: y + clipView.bounds.height),
            in: container
        )
        clipView.scroll(to: NSPoint(x: clipView.bounds.origin.x, y: y))
        scrollView.reflectScrolledClipView(clipView)
    }

    /// The top of `line` (clamped to the last line) in the text view's coordinates, laid out down to it first.
    private func lineTop(ofLine line: Int) -> CGFloat? {
        guard let layoutManager = textView.layoutManager, let container = textView.textContainer else {
            return nil
        }
        let index = buffer.lineIndex
        let start = index.lineStart(min(max(0, line), index.lineCount - 1))
        let fragment: NSRect
        if start < index.textLength {
            layoutManager.ensureLayout(forCharacterRange: NSRange(location: 0, length: start + 1))
            fragment = layoutManager.lineFragmentRect(
                forGlyphAt: layoutManager.glyphIndexForCharacter(at: start), effectiveRange: nil
            )
        } else {
            layoutManager.ensureLayout(for: container)
            fragment = layoutManager.extraLineFragmentRect
        }
        return fragment.minY + textView.textContainerOrigin.y
    }
}
