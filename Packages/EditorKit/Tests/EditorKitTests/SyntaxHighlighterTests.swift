import AppKit
@testable import EditorKit
import Testing

@MainActor
struct SyntaxHighlighterTests {
    private static func document(lines: Int) -> String {
        (0 ..< lines).map { "let value\($0) = \($0) // note" }.joined(separator: "\n")
    }

    @Test func colorsTokensAtExactCharacters() {
        let harness = EditorHarness(text: "let x = \"s\" // hi\nfunc f() {}")
        defer { harness.close() }
        harness.highlight()
        #expect(harness.color(at: 0) == harness.expected(.keyword))
        #expect(harness.color(at: 2) == harness.expected(.keyword))
        #expect(harness.color(at: 3) == nil)
        #expect(harness.color(at: 4) == nil)
        #expect(harness.color(at: 6) == harness.expected(.punctuation))
        #expect(harness.color(at: 8) == harness.expected(.string))
        #expect(harness.color(at: 10) == harness.expected(.string))
        #expect(harness.color(at: 12) == harness.expected(.comment))
        #expect(harness.color(at: 16) == harness.expected(.comment))
        #expect(harness.color(at: 18) == harness.expected(.keyword))
        #expect(harness.color(at: 23) == harness.expected(.function))
    }

    @Test func firstPaintLexesOnlyAroundTheVisibleLines() {
        let harness = EditorHarness(text: Self.document(lines: 10000))
        defer { harness.close() }
        harness.highlight()
        let lexed = harness.controller.highlighter.lexedLineCount
        #expect(lexed > 0)
        #expect(lexed < 1000)
        #expect(harness.color(at: 0) == harness.expected(.keyword))
    }

    @Test func oneLineEditRelexesOnlyTheEditedLine() {
        let harness = EditorHarness(text: Self.document(lines: 1000))
        defer { harness.close() }
        harness.highlight()
        let lineStart = harness.buffer.lineIndex.lineStart(10)
        harness.textView.setSelectedRange(NSRange(location: lineStart + 4, length: 0))
        harness.type("x")
        #expect(harness.controller.highlighter.lastEditRelexedLineCount <= 2)
        harness.highlight()
        #expect(harness.color(at: lineStart) == harness.expected(.keyword))
        #expect(harness.color(at: lineStart + 4) == nil)
    }

    @Test func openingBlockCommentRecolorsFollowingLinesAndClosingRestoresThem() {
        let harness = EditorHarness(text: Self.document(lines: 50))
        defer { harness.close() }
        harness.highlight()
        let line20 = harness.buffer.lineIndex.lineStart(20)
        #expect(harness.color(at: line20) == harness.expected(.keyword))

        harness.textView.setSelectedRange(NSRange(location: 0, length: 0))
        harness.type("/*")
        harness.highlight()
        let shifted = harness.buffer.lineIndex.lineStart(20)
        #expect(harness.color(at: shifted) == harness.expected(.comment))
        #expect(harness.controller.highlighter.lastEditRelexedLineCount >= 50)

        harness.textView.setSelectedRange(NSRange(location: 0, length: 2))
        harness.type("")
        harness.highlight()
        #expect(harness.buffer.text.hasPrefix("let value0"))
        #expect(harness.color(at: line20) == harness.expected(.keyword))
        #expect(harness.color(at: 0) == harness.expected(.keyword))
    }

    @Test func highlightingDoesNotTouchChangeCountOrUndo() {
        let harness = EditorHarness(text: Self.document(lines: 100))
        defer { harness.close() }
        harness.highlight()
        harness.controller.update(
            buffer: harness.buffer,
            configuration: TestPalette.configuration(language: .python)
        )
        harness.highlight()
        #expect(harness.buffer.changeCount == 0)
        #expect(!harness.buffer.isDirty)
        #expect(!harness.buffer.undoManager.canUndo)
    }

    @Test func disablingHighlightingRemovesColors() {
        let harness = EditorHarness(text: "let x = 1")
        defer { harness.close() }
        harness.highlight()
        #expect(harness.color(at: 0) == harness.expected(.keyword))
        var configuration = TestPalette.configuration()
        configuration.highlightsSyntax = false
        harness.controller.update(buffer: harness.buffer, configuration: configuration)
        harness.highlight()
        #expect(harness.color(at: 0) == nil)
    }

    @Test func languageChangeRecolors() {
        let harness = EditorHarness(text: "def f(): pass")
        defer { harness.close() }
        harness.highlight()
        #expect(harness.color(at: 0) == nil)
        harness.controller.update(
            buffer: harness.buffer,
            configuration: TestPalette.configuration(language: .python)
        )
        harness.highlight()
        #expect(harness.color(at: 0) == harness.expected(.keyword))
    }

    @Test func drawingTheViewHighlights() {
        let harness = EditorHarness(text: "let x = 1")
        defer { harness.close() }
        harness.controller.scrollView.display()
        #expect(harness.color(at: 0) == harness.expected(.keyword))
    }
}
