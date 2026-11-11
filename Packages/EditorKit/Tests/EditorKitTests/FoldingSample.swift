import AppKit
@testable import EditorKit

/// A Swift sample with nested regions for the folding view tests, and helpers to read what the layout shows.
@MainActor
enum FoldingSample {
    /// Regions: line 0 (the struct, lines 1–6 inside its braces), line 1 (`first`), line 4 (`second`).
    static let text = """
    struct Sample {
        func first() {
            value(1)
        }
        func second() {
            value(2)
        }
    }

    """

    static func harness(
        _ text: String = FoldingSample.text,
        configuration: EditorConfiguration = TestPalette.configuration()
    ) -> EditorHarness {
        let harness = EditorHarness(text: text, configuration: configuration)
        harness.controller.scrollView.layoutSubtreeIfNeeded()
        _ = harness.controller.foldRegions // Found now, so the gutter's markers need not wait for the background.
        return harness
    }

    /// The region whose header is `line`.
    static func region(_ harness: EditorHarness, line: Int) -> FoldRegion? {
        harness.controller.foldRegions.first { $0.line == line }
    }

    /// The lines the gutter numbers (0-based), i.e. the lines laid out and not folded away.
    static func shownLines(_ harness: EditorHarness) -> [Int] {
        harness.controller.gutter.shownLines().map(\.line)
    }

    /// The number of line fragments the text lays out in (no soft wrap: one per shown line).
    static func fragmentCount(_ harness: EditorHarness) -> Int {
        guard let layoutManager = harness.layoutManager, let container = harness.textView.textContainer else {
            return 0
        }
        layoutManager.ensureLayout(for: container)
        var count = 0
        layoutManager.enumerateLineFragments(
            forGlyphRange: NSRange(location: 0, length: layoutManager.numberOfGlyphs)
        ) { _, _, _, _, _ in
            count += 1
        }
        return count
    }

    /// Whether the glyph of the character at `offset` is a null glyph (folded away).
    static func isNullGlyph(_ harness: EditorHarness, at offset: Int) -> Bool {
        guard let layoutManager = harness.layoutManager else {
            return false
        }
        return layoutManager.propertyForGlyph(at: layoutManager.glyphIndexForCharacter(at: offset)) == .null
    }

    /// The text a fold hides.
    static func hiddenText(_ harness: EditorHarness, _ fold: Range<Int>) -> String {
        harness.buffer.storage.mutableString.substring(with: NSRange(fold))
    }

    /// A point in the middle of `line`'s marker in gutter coordinates.
    static func markerPoint(_ harness: EditorHarness, line: Int) -> NSPoint? {
        let gutter = harness.controller.gutter
        guard let fragment = gutter.shownLines().first(where: { $0.line == line })?.fragment else {
            return nil
        }
        let textView = harness.textView
        let inText = NSPoint(x: 0, y: fragment.midY + textView.textContainerOrigin.y)
        let inGutter = gutter.convert(inText, from: textView)
        return NSPoint(x: gutter.bounds.width - gutter.foldMarkerColumnWidth / 2, y: inGutter.y)
    }
}
