import AppKit

/// Code folding in the text view (step 44 item 5): the placeholder of each folded range, a faint rounded box with
/// "⋯" after the visible start of the fold, and a click on it, which unfolds. Hiding itself is the layout manager's
/// (`FoldingLayoutDelegate`), and the folds' state is `EditorFolding`'s.
extension EditorTextView {
    /// A midline ellipsis, centered on the line (a "…" sits on the baseline, low in the box).
    static let foldPlaceholderText = "\u{22EF}"

    /// Whether the character at `offset` is folded away (not drawn).
    func isFoldHidden(_ offset: Int) -> Bool {
        folding?.folds.isHidden(offset) ?? false
    }

    /// The placeholder boxes of the folds laid out in `rect` (view coordinates), with the fold each one shows.
    func foldPlaceholders(in rect: NSRect) -> [(fold: Range<Int>, box: NSRect)] {
        guard let folds = folding?.folds, !folds.isEmpty, let layoutManager, let textContainer else {
            return []
        }
        let origin = textContainerOrigin
        let glyphs = layoutManager.glyphRange(
            forBoundingRect: rect.offsetBy(dx: -origin.x, dy: -origin.y),
            in: textContainer
        )
        let characters = layoutManager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        return folds.hidden(intersecting: characters.location ..< NSMaxRange(characters) + 1).compactMap { hidden in
            let glyph = layoutManager.glyphIndexForCharacter(at: hidden.lowerBound)
            let box = layoutManager.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: textContainer)
                .offsetBy(dx: origin.x, dy: origin.y)
            return box.isEmpty ? nil : (hidden, box)
        }
    }

    func drawFoldPlaceholders(in rect: NSRect) {
        guard let colors = foldPlaceholderColors else {
            return
        }
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font ?? NSFont.monospacedSystemFont(ofSize: NSFont.systemFontSize, weight: .regular),
            .foregroundColor: colors.text,
        ]
        let label = Self.foldPlaceholderText as NSString
        let size = label.size(withAttributes: attributes)
        for placeholder in foldPlaceholders(in: rect) where placeholder.box.intersects(rect) {
            let box = placeholder.box.insetBy(
                dx: EditorLayout.foldPlaceholderHorizontalInset,
                dy: EditorLayout.foldPlaceholderVerticalInset
            )
            colors.fill.setFill()
            NSBezierPath(
                roundedRect: box,
                xRadius: EditorLayout.foldPlaceholderCornerRadius,
                yRadius: EditorLayout.foldPlaceholderCornerRadius
            ).fill()
            label.draw(
                at: NSPoint(x: box.midX - size.width / 2, y: placeholder.box.midY - size.height / 2),
                withAttributes: attributes
            )
        }
    }

    /// A click at `point` (view coordinates) on a placeholder unfolds its fold and puts the caret where the fold
    /// started; returns whether there was one.
    func unfoldPlaceholder(at point: NSPoint) -> Bool {
        guard let folding,
              let hit = foldPlaceholders(in: NSRect(origin: point, size: .zero).insetBy(dx: -1, dy: -1))
                  .first(where: { $0.box.contains(point) })
        else {
            return false
        }
        folding.unfold(folding.folds.folds.filter { hit.fold.contains($0.lowerBound) })
        setSelectedRange(NSRange(location: hit.fold.lowerBound, length: 0))
        return true
    }
}
