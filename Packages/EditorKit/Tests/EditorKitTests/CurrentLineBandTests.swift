import AppKit
@testable import EditorKit
import Testing

/// The current-line band leaves no stale copies: the rect the next selection change clears (`currentLineRect`) is
/// the band as drawn, also when layout moved the line after the selection changed.
@MainActor
struct CurrentLineBandTests {
    /// Non-contiguous layout: the band asked for right after the selection moved sits on an estimated line position;
    /// once layout is complete the drawn band is elsewhere, and the draw pass must take over the real one.
    @Test func theDrawPassAdoptsTheBandWhereLayoutPutsTheLine() throws {
        let harness = EditorHarness(text: (0 ..< 200).map { "line \($0)" }.joined(separator: "\n"))
        defer { harness.close() }
        let textView = harness.textView
        let caret = harness.buffer.lineIndex.lineStart(120)
        textView.setSelectedRange(NSRange(location: caret, length: 0))
        let layoutManager = try #require(textView.layoutManager)
        let container = try #require(textView.textContainer)
        layoutManager.ensureLayout(for: container)
        let drawn = try #require(textView.currentLineBand())
        try #require(textView.currentLineRect != drawn, "layout did not move the line; the case is not exercised")
        textView.viewWillDraw()
        #expect(textView.currentLineRect == drawn)
    }

    /// Soft wrap: a narrower window wraps the long line above the caret onto more rows and moves the caret's line
    /// down without a selection change.
    @Test func aRewrapAboveTheCaretMovesTheStoredBand() throws {
        let long = String(repeating: "word ", count: 60)
        let harness = EditorHarness(text: "\(long)\ncaret line\nlast")
        defer { harness.close() }
        var configuration = TestPalette.configuration()
        configuration.wrapsLines = true
        harness.controller.update(buffer: harness.buffer, configuration: configuration)
        let textView = harness.textView
        textView.setSelectedRange(NSRange(location: (long as NSString).length + 1, length: 0))
        textView.viewWillDraw()
        let before = textView.currentLineRect
        harness.window.setContentSize(NSSize(width: EditorHarness.windowSize.width / 2, height: 600))
        let after = try #require(textView.currentLineBand())
        try #require(after.minY > before.minY, "the rewrap did not move the caret line")
        textView.viewWillDraw()
        #expect(textView.currentLineRect == after)
    }

    @Test func aSelectionDropsTheStoredBand() {
        let harness = EditorHarness(text: "a\nb\nc")
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: 2, length: 0))
        #expect(harness.textView.currentLineRect != .zero)
        harness.textView.setSelectedRange(NSRange(location: 0, length: 3))
        harness.textView.viewWillDraw()
        #expect(harness.textView.currentLineRect == .zero)
    }
}
