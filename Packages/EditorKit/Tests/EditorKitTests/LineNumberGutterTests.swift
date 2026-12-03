import AppKit
@testable import EditorKit
import Testing

@MainActor
struct LineNumberGutterTests {
    private static func lines(_ count: Int) -> String {
        (1 ... count).map { "line \($0)" }.joined(separator: "\n")
    }

    /// Pixels darker than this count as drawn text ("W" is a `type` token, purple, brightness ≈ 0.65; the
    /// background is white).
    private static let inkBrightness: CGFloat = 0.8

    /// Regression: the gutter filled its whole dirty rect, which (views do not clip to bounds on macOS 14+) painted
    /// the background over the text whenever the scroll view drew as a whole.
    @Test(.tags(.rendering), .runsRendering) func gutterDoesNotPaintOverTheText() throws {
        let harness = EditorHarness(text: "WWWWWWWWWWWWWWWWWWWW\nWWWWWWWWWWWWWWWWWWWW")
        defer { harness.close() }
        harness.highlight()
        let scrollView = harness.controller.scrollView
        scrollView.layoutSubtreeIfNeeded()
        let rep = try #require(scrollView.bitmapImageRepForCachingDisplay(in: scrollView.bounds))
        scrollView.cacheDisplay(in: scrollView.bounds, to: rep)
        let scale = CGFloat(rep.pixelsWide) / scrollView.bounds.width
        let gutterEnd = Int((harness.controller.gutter.ruleThickness + 1) * scale)
        var inkPixels = 0
        for x in gutterEnd ..< min(rep.pixelsWide, gutterEnd + Int(200 * scale)) {
            for y in 0 ..< min(rep.pixelsHigh, Int(40 * scale)) {
                if let color = rep.colorAt(x: x, y: y), color.brightnessComponent < Self.inkBrightness {
                    inkPixels += 1
                }
            }
        }
        #expect(inkPixels > 100, "text right of the gutter is drawn (\(inkPixels) ink pixels)")
    }

    @Test func widthGrowsFromThreeToFiveDigits() {
        let small = EditorHarness(text: Self.lines(5))
        let threeDigits = EditorHarness(text: Self.lines(999))
        let fiveDigits = EditorHarness(text: Self.lines(10000))
        defer {
            small.close()
            threeDigits.close()
            fiveDigits.close()
        }
        for harness in [small, threeDigits, fiveDigits] {
            harness.highlight()
        }
        #expect(small.controller.gutter.ruleThickness == threeDigits.controller.gutter.ruleThickness)
        #expect(fiveDigits.controller.gutter.ruleThickness > threeDigits.controller.gutter.ruleThickness)
        let gutter = small.controller.gutter
        #expect(gutter.thickness(forLineCount: 10000) > gutter.thickness(forLineCount: 1000))
        #expect(gutter.thickness(forLineCount: 1000) > gutter.thickness(forLineCount: 999))
    }

    @Test func gutterGrowsWhenEditsAddADigit() {
        let harness = EditorHarness(text: Self.lines(999))
        defer { harness.close() }
        harness.highlight()
        let before = harness.controller.gutter.ruleThickness
        harness.textView.setSelectedRange(NSRange(location: 0, length: 0))
        harness.type("\n")
        harness.highlight()
        #expect(harness.controller.gutter.ruleThickness > before)
    }

    @Test func gutterIsTheScrollViewsVerticalRuler() {
        let harness = EditorHarness(text: "x")
        defer { harness.close() }
        #expect(harness.controller.scrollView.verticalRulerView === harness.controller.gutter)
        #expect(harness.controller.scrollView.rulersVisible)
        #expect(harness.controller.gutter.clientView === harness.textView)
    }

    @Test func drawingTheGutterDoesNotCrash() {
        let harness = EditorHarness(text: Self.lines(300) + "\n")
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: harness.buffer.storage.length, length: 0))
        harness.controller.scrollView.display()
        let empty = EditorHarness(text: "")
        defer { empty.close() }
        empty.controller.scrollView.display()
        #expect(empty.buffer.lineCount == 1)
    }
}
