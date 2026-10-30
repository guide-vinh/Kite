import AppKit
@testable import EditorKit
import Testing

@MainActor
struct LineNumberGutterTests {
    private static func lines(_ count: Int) -> String {
        (1 ... count).map { "line \($0)" }.joined(separator: "\n")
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
