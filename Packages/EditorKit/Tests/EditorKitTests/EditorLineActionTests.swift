import AppKit
@testable import EditorKit
import Testing

/// The line actions and Go to Line on a real editor (`EditorBuffer.perform(_:)`, `goTo(line:column:)`): each is one
/// undo step through the text view's edit path, marks the buffer dirty, keeps the selection on the moved text, and
/// does nothing where it cannot act.
@MainActor
struct EditorLineActionTests {
    private static let longText = (1 ... 400).map { "line \($0)" }.joined(separator: "\n")

    private func harness(_ text: String, selection: NSRange, language: SyntaxLanguage = .swift) -> EditorHarness {
        let harness = EditorHarness(text: text, configuration: TestPalette.configuration(language: language))
        harness.textView.setSelectedRange(selection)
        return harness
    }

    /// Runs `action`, then checks the text, the selection, that one undo restores the text and one redo repeats it.
    private func expect(
        _ action: EditorLineAction, on text: String, selection: NSRange,
        gives expected: String, selecting newSelection: NSRange
    ) {
        let harness = harness(text, selection: selection)
        defer { harness.close() }
        #expect(harness.buffer.perform(action), "\(action)")
        harness.finishEvent()
        #expect(harness.buffer.text == expected, "\(action)")
        #expect(harness.textView.selectedRange() == newSelection, "\(action)")
        #expect(harness.buffer.isDirty, "\(action)")
        harness.buffer.undoManager.undo()
        #expect(harness.buffer.text == text, "\(action): one undo step restores the text")
        #expect(!harness.buffer.isDirty, "\(action)")
        harness.buffer.undoManager.redo()
        #expect(harness.buffer.text == expected, "\(action)")
    }

    @Test func eachLineActionIsOneUndoStep() {
        let text = "a\n  b\nc\n"
        expect(
            .toggleComment,
            on: text,
            selection: NSRange(location: 0, length: 4),
            gives: "// a\n//   b\nc\n",
            selecting: NSRange(location: 0, length: 10)
        )
        expect(
            .duplicate,
            on: text,
            selection: NSRange(location: 0, length: 0),
            gives: "a\na\n  b\nc\n",
            selecting: NSRange(location: 2, length: 0)
        )
        expect(
            .deleteLine,
            on: text,
            selection: NSRange(location: 3, length: 0),
            gives: "a\nc\n",
            selecting: NSRange(location: 2, length: 0)
        )
        expect(
            .moveUp,
            on: text,
            selection: NSRange(location: 4, length: 1),
            gives: "  b\na\nc\n",
            selecting: NSRange(location: 2, length: 1)
        )
        expect(
            .moveDown,
            on: text,
            selection: NSRange(location: 0, length: 0),
            gives: "  b\na\nc\n",
            selecting: NSRange(location: 4, length: 0)
        )
    }

    @Test func actionsThatCannotActChangeNothing() {
        let plain = harness("text", selection: NSRange(location: 0, length: 0), language: .plainText)
        defer { plain.close() }
        #expect(!plain.buffer.perform(.toggleComment), "plain text has no line comment")
        #expect(!plain.buffer.perform(.moveUp))
        #expect(!plain.buffer.perform(.moveDown))
        #expect(plain.buffer.text == "text")
        #expect(!plain.buffer.isDirty)
        #expect(!plain.buffer.undoManager.canUndo)
        #expect(!EditorBuffer(text: "a\nb").perform(.deleteLine), "no editor shows the buffer")
    }

    @Test func aReadOnlyEditorIsNotEdited() {
        let harness = EditorHarness(text: "a\nb\n", configuration: TestPalette.configuration(isEditable: false))
        defer { harness.close() }
        for action in EditorLineAction.allCases {
            #expect(!harness.buffer.perform(action), "\(action)")
        }
        #expect(harness.buffer.text == "a\nb\n")
        #expect(!harness.buffer.isDirty)
    }

    @Test func lineActionsReachTheHighlighter() {
        let harness = harness("let a = 1\n", selection: NSRange(location: 0, length: 0))
        defer { harness.close() }
        harness.highlight()
        #expect(harness.color(at: 0) == harness.expected(.keyword))
        #expect(harness.buffer.perform(.toggleComment))
        harness.highlight()
        #expect(harness.buffer.text == "// let a = 1\n")
        #expect(harness.color(at: 3) == harness.expected(.comment), "the commented line is colored as a comment")
    }

    // MARK: Go to Line

    private func isVisible(_ offset: Int, in harness: EditorHarness) -> Bool {
        guard let layoutManager = harness.layoutManager, let container = harness.textView.textContainer else {
            return false
        }
        let glyphs = layoutManager.glyphRange(
            forCharacterRange: NSRange(location: offset, length: 1), actualCharacterRange: nil
        )
        return harness.textView.visibleRect.intersects(layoutManager.boundingRect(forGlyphRange: glyphs, in: container))
    }

    @Test func goToLineMovesTheCaretScrollsAndFocuses() {
        let harness = harness(Self.longText, selection: NSRange(location: 0, length: 0))
        defer { harness.close() }
        harness.window.makeFirstResponder(nil)
        let target = harness.buffer.range(line: 350, column: 3)
        #expect(!isVisible(target.location, in: harness))

        harness.buffer.goTo(line: 350, column: 3)

        #expect(harness.textView.selectedRange() == NSRange(location: target.location, length: 0))
        #expect(isVisible(target.location, in: harness))
        #expect(harness.window.firstResponder === harness.textView)
    }

    @Test func goToLineClampsToTheLastLineAndTheLineEnd() {
        let harness = harness("one\ntwo\nthré", selection: NSRange(location: 0, length: 0))
        defer { harness.close() }
        harness.buffer.goTo(line: 99)
        #expect(harness.textView.selectedRange() == NSRange(location: 8, length: 0), "the last line's start")
        harness.buffer.goTo(line: 3, column: 99)
        #expect(harness.textView.selectedRange() == NSRange(location: 12, length: 0), "the last line's end")
        harness.buffer.goTo(line: 2, column: 2)
        #expect(harness.textView.selectedRange() == NSRange(location: 5, length: 0))
    }
}
