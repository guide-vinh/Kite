import AppKit
@testable import EditorKit
import Testing

/// AUDITBASIC 3: after ⇧↓ ⇧→ then →, the live capture still showed the selection tint although AX reported no
/// selection. Here the editor collapses the same selection and is drawn again: the old selection is plain background
/// and the caret's line has the band. (It passes without a code change: in the audit the live-check hook sent → to
/// the system's Writing Tools button window, in front while text was selected, not to the editor; with the hook
/// fixed, AB.editor's capture after → shows no tint and the band on line 7.)
@MainActor
struct SelectionCollapseRedrawTests {
    private static let text = """
    struct Sample {
        let value = 1
        let label = "value (in a string)"

        func describe() -> String {
            let hidden = value + 1
            return "\\(label): \\(hidden) and value again"
        }
    }
    """
    /// How far right of the line's last character the sample is taken (inside the selection's line-end part).
    private static let sampleInset: CGFloat = 40

    @Test(.tags(.rendering), .runsRendering) func collapsingTheSelectionLeavesNoTintAndShowsTheBand() throws {
        let harness = EditorHarness(text: Self.text)
        defer { harness.close() }
        let textView = harness.textView
        let lines = harness.buffer.lineIndex
        textView.setSelectedRange(NSRange(location: lines.lineStart(5) + 8, length: 0))
        let plain = try pixel(in: textView, at: Self.endOfLine(5, lines: lines, in: textView))
        textView.moveDownAndModifySelection(nil)
        textView.moveRightAndModifySelection(nil)
        try #require(textView.selectedRange().length > 0)
        let point = try Self.endOfLine(5, lines: lines, in: textView)
        let tinted = try pixel(in: textView, at: point)
        try #require(tinted != plain, "the selection tints line 6 past its text")

        textView.moveRight(nil)

        #expect(textView.selectedRange().length == 0)
        #expect(try pixel(in: textView, at: point) == plain, "no tint is left on line 6")
        let band = try #require(textView.currentLineBand())
        let bandPoint = NSPoint(x: point.x, y: band.midY)
        #expect(try pixel(in: textView, at: bandPoint) != plain, "line 7 has the current-line band")
    }

    /// A point on line `line` (0-based) to the right of its text, in view coordinates.
    private static func endOfLine(_ line: Int, lines: LineIndex, in textView: EditorTextView) throws -> NSPoint {
        let layoutManager = try #require(textView.layoutManager)
        let next = lines.lineStart(line + 1) - 1
        let glyph = layoutManager.glyphIndexForCharacter(at: next)
        let fragment = layoutManager.lineFragmentUsedRect(forGlyphAt: glyph, effectiveRange: nil)
        return NSPoint(
            x: fragment.maxX + textView.textContainerOrigin.x + sampleInset,
            y: fragment.midY + textView.textContainerOrigin.y
        )
    }

    /// The color drawn at `point` (a full draw of the view, as the next display pass does).
    private func pixel(in view: NSView, at point: NSPoint) throws -> NSColor {
        let rect = view.visibleRect
        let rep = try #require(view.bitmapImageRepForCachingDisplay(in: rect))
        view.cacheDisplay(in: rect, to: rep)
        let scale = CGFloat(rep.pixelsWide) / rect.width
        let x = Int((point.x - rect.minX) * scale)
        let y = Int((point.y - rect.minY) * scale) // The editor is flipped, as the bitmap's rows are.
        return try #require(rep.colorAt(x: x, y: y))
    }
}
