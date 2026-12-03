import AppKit
@testable import EditorKit
import Testing

/// Bracket matching, Show Whitespace and the soft wrap toggle in a hosted editor.
@MainActor
struct EditingAidsViewTests {
    @Test func theCaretNextToABracketBoxesThePair() {
        let harness = EditorHarness(text: "f(a[1])")
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: 2, length: 0))
        #expect(harness.textView.bracketPair == BracketPair(open: 1, close: 6))
        #expect(harness.textView.bracketBoxes(for: harness.textView.bracketPair).count == 2)
        harness.textView.setSelectedRange(NSRange(location: 6, length: 0))
        #expect(harness.textView.bracketPair == BracketPair(open: 3, close: 5))
        harness.textView.setSelectedRange(NSRange(location: 0, length: 1))
        #expect(harness.textView.bracketPair == nil)
    }

    @Test func bracketsInStringsAndCommentsAreSkipped() {
        let harness = EditorHarness(text: "f(\")\", // )\n x)")
        defer { harness.close() }
        harness.highlight()
        harness.textView.setSelectedRange(NSRange(location: 2, length: 0))
        #expect(harness.textView.bracketPair == BracketPair(open: 1, close: 14))
        harness.textView.setSelectedRange(NSRange(location: 4, length: 0))
        #expect(harness.textView.bracketPair == nil)
    }

    @Test func typingAClosingBracketBoxesItsOpener() {
        let harness = EditorHarness(text: "g(x")
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: 3, length: 0))
        harness.type(")")
        #expect(harness.textView.bracketPair == BracketPair(open: 1, close: 3))
    }

    @Test func whitespaceMarksAreFoundOnlyWhenShown() {
        let harness = EditorHarness(text: "a b\tc  d")
        defer { harness.close() }
        let bounds = harness.textView.bounds
        #expect(harness.textView.whitespaceMarks(in: bounds).isEmpty)
        var configuration = TestPalette.configuration()
        configuration.showsWhitespace = true
        harness.controller.update(buffer: harness.buffer, configuration: configuration)
        let marks = harness.textView.whitespaceMarks(in: bounds)
        #expect(marks.map(\.isTab) == [false, true, false, false])
    }

    @Test(.tags(.rendering), .runsRendering) func showingWhitespaceDrawsMarksWithoutChangingTheText() throws {
        let text = "a  b\t\tc"
        let harness = EditorHarness(text: text)
        defer { harness.close() }
        let undoBefore = harness.buffer.undoManager.canUndo
        let plain = try image(of: harness.textView)
        var configuration = TestPalette.configuration()
        configuration.showsWhitespace = true
        harness.controller.update(buffer: harness.buffer, configuration: configuration)
        let marked = try image(of: harness.textView)
        #expect(plain != marked)
        #expect(harness.buffer.text == text)
        #expect(harness.buffer.changeCount == 0)
        #expect(!harness.buffer.isDirty)
        #expect(harness.buffer.undoManager.canUndo == undoBefore)
        configuration.showsWhitespace = false
        harness.controller.update(buffer: harness.buffer, configuration: configuration)
        #expect(try image(of: harness.textView) == plain)
    }

    @Test func turningSoftWrapOnKeepsTheCaretLineInView() throws {
        let long = String(repeating: "word ", count: 400)
        let text = (0 ..< 40).map { "line \($0) " + long }.joined(separator: "\n")
        let harness = EditorHarness(text: text)
        defer { harness.close() }
        let caretLine = 30
        let caret = harness.buffer.lineIndex.lineStart(caretLine)
        harness.textView.setSelectedRange(NSRange(location: caret, length: 0))
        harness.textView.scrollRangeToVisible(NSRange(location: caret, length: 0))
        var configuration = TestPalette.configuration()
        configuration.wrapsLines = true
        harness.controller.update(buffer: harness.buffer, configuration: configuration)
        let layoutManager = try #require(harness.layoutManager)
        let glyph = layoutManager.glyphIndexForCharacter(at: caret)
        let line = layoutManager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
            .offsetBy(dx: 0, dy: harness.textView.textContainerOrigin.y)
        #expect(harness.textView.visibleRect.intersects(line))
        #expect(harness.textView.selectedRange() == NSRange(location: caret, length: 0))
    }

    /// The gutter overlays the clip view (a leading content inset): a wrapped text view is as wide as the clip view
    /// LESS that inset, also after the window is resized (checked before each draw), so no line runs past the edge.
    @Test func wrappedTextStaysInsideTheVisibleWidth() throws {
        let harness = EditorHarness(text: (0 ..< 200).map { "row \($0) " + String(repeating: "x ", count: 80) }
            .joined(separator: "\n"))
        defer { harness.close() }
        var configuration = TestPalette.configuration()
        configuration.wrapsLines = true
        harness.controller.update(buffer: harness.buffer, configuration: configuration)
        let clip = harness.controller.scrollView.contentView
        #expect(harness.textView.frame.width == clip.bounds.width - clip.contentInsets.left, "when turned on")
        for width: CGFloat in [500, 900, 640] {
            harness.window.setContentSize(NSSize(width: width, height: 400))
            harness.window.layoutIfNeeded()
            harness.controller.updateHighlighting() // What runs before each draw.
            let clipView = harness.controller.scrollView.contentView
            let visible = clipView.bounds.width - clipView.contentInsets.left
            #expect(clipView.contentInsets.left > 0, "the gutter's inset")
            #expect(harness.textView.frame.width == visible, "after a resize to \(width)")
            let container = try #require(harness.textView.textContainer)
            #expect(container.size.width <= visible, "after a resize to \(width)")
        }
    }

    private func image(of view: NSView) throws -> Data {
        view.displayIfNeeded()
        let rect = NSRect(x: 0, y: 0, width: 200, height: 40)
        let rep = try #require(view.bitmapImageRepForCachingDisplay(in: rect))
        view.cacheDisplay(in: rect, to: rep)
        return try #require(rep.tiffRepresentation)
    }
}
