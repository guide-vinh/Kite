import AppKit

/// Hides folded text in the layout only (TextKit 1): the text, its attributes, the undo stack and the change count
/// stay as they are. The glyphs of a hidden range become null glyphs and its line breaks lay out with zero advance,
/// so the range takes no room; its first character becomes a control glyph laid out as `placeholderWidth` of
/// whitespace, where the text view draws the placeholder (`EditorTextView+Folding`).
@MainActor
final class FoldingLayoutDelegate: NSObject, @preconcurrency NSLayoutManagerDelegate {
    /// The folds of the shown document.
    var folds: () -> FoldSet = { FoldSet() }
    /// The width the placeholder takes on its line (points).
    var placeholderWidth: CGFloat = 0
    /// The width of any other control character laid out as whitespace (one space of the editor font, points).
    var spaceWidth: CGFloat = 0

    func layoutManager(
        _ layoutManager: NSLayoutManager,
        shouldGenerateGlyphs glyphs: UnsafePointer<CGGlyph>,
        properties: UnsafePointer<NSLayoutManager.GlyphProperty>,
        characterIndexes: UnsafePointer<Int>,
        font: NSFont,
        forGlyphRange glyphRange: NSRange
    ) -> Int {
        let count = glyphRange.length
        let folds = folds()
        guard count > 0, !folds.isEmpty else {
            return 0
        }
        let ranges = folds.hidden(intersecting: characterIndexes[0] ..< characterIndexes[count - 1] + 1)
        guard !ranges.isEmpty else {
            return 0
        }
        var changed = Array(UnsafeBufferPointer(start: properties, count: count))
        var rangeIndex = ranges.startIndex
        for glyph in 0 ..< count {
            let character = characterIndexes[glyph]
            while rangeIndex < ranges.endIndex, ranges[rangeIndex].upperBound <= character {
                rangeIndex += 1
            }
            guard rangeIndex < ranges.endIndex, ranges[rangeIndex].lowerBound <= character else {
                continue
            }
            changed[glyph] = character == ranges[rangeIndex].lowerBound ? .controlCharacter : .null
        }
        changed.withUnsafeBufferPointer { buffer in
            if let base = buffer.baseAddress {
                layoutManager.setGlyphs(
                    glyphs,
                    properties: base,
                    characterIndexes: characterIndexes,
                    font: font,
                    forGlyphRange: glyphRange
                )
            }
        }
        return count
    }

    func layoutManager(
        _: NSLayoutManager,
        shouldUse action: NSLayoutManager.ControlCharacterAction,
        forControlCharacterAt charIndex: Int
    ) -> NSLayoutManager.ControlCharacterAction {
        guard let range = folds().hiddenRange(containing: charIndex) else {
            return action
        }
        return charIndex == range.lowerBound ? .whitespace : .zeroAdvancement
    }

    func layoutManager(
        _: NSLayoutManager,
        boundingBoxForControlGlyphAt _: Int,
        for _: NSTextContainer,
        proposedLineFragment proposedRect: NSRect,
        glyphPosition: NSPoint,
        characterIndex: Int
    ) -> NSRect {
        let isPlaceholder = folds().hiddenRange(containing: characterIndex)?.lowerBound == characterIndex
        return NSRect(
            x: glyphPosition.x,
            y: 0,
            width: isPlaceholder ? placeholderWidth : spaceWidth,
            height: proposedRect.height
        )
    }
}
