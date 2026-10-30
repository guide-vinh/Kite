import AppKit
@testable import EditorKit
import Testing

@MainActor
struct EditorBufferTests {
    @Test func newBufferIsClean() {
        let buffer = EditorBuffer(text: "a\nb")
        #expect(!buffer.isDirty)
        #expect(buffer.changeCount == 0)
        #expect(buffer.text == "a\nb")
        #expect(buffer.lineCount == 2)
    }

    @Test func userEditMakesDirtyAndSaveMakesClean() {
        let harness = EditorHarness(text: "let a = 1")
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: 9, length: 0))
        harness.type("2")
        #expect(harness.buffer.text == "let a = 12")
        #expect(harness.buffer.changeCount == 1)
        #expect(harness.buffer.isDirty)
        harness.buffer.markSaved()
        #expect(!harness.buffer.isDirty)
        harness.type("3")
        #expect(harness.buffer.isDirty)
    }

    @Test func savingAnOlderChangeCountStaysDirty() {
        let harness = EditorHarness(text: "x")
        defer { harness.close() }
        harness.type("a")
        let countAtSaveStart = harness.buffer.changeCount
        harness.type("b")
        harness.buffer.markSaved(changeCount: countAtSaveStart)
        #expect(harness.buffer.isDirty)
        harness.buffer.markSaved()
        #expect(!harness.buffer.isDirty)
    }

    @Test func typingThenUndoingIsClean() {
        let harness = EditorHarness(text: "x")
        defer { harness.close() }
        harness.type("a")
        #expect(harness.buffer.isDirty)
        harness.buffer.undoManager.undo()
        #expect(harness.buffer.text == "x")
        #expect(!harness.buffer.isDirty)
    }

    @Test func undoingBackToTheSavedTextIsClean() {
        let harness = EditorHarness(text: "x")
        defer { harness.close() }
        harness.type("a")
        harness.finishEvent()
        harness.buffer.markSaved()
        harness.type("b")
        #expect(harness.buffer.isDirty)
        harness.buffer.undoManager.undo()
        #expect(harness.buffer.text == "ax") // The caret starts at 0.
        #expect(!harness.buffer.isDirty)
        harness.buffer.undoManager.redo()
        #expect(harness.buffer.isDirty)
    }

    @Test func savedTextPassedWithAnOlderCountMakesUndoClean() {
        let harness = EditorHarness(text: "x")
        defer { harness.close() }
        harness.type("a")
        let countAtSaveStart = harness.buffer.changeCount
        let textAtSaveStart = harness.buffer.text
        harness.finishEvent()
        harness.textView.breakUndoCoalescing() // A separate undo step, as after a pause in typing.
        harness.type("b")
        harness.buffer.markSaved(changeCount: countAtSaveStart, text: textAtSaveStart)
        #expect(harness.buffer.isDirty)
        harness.buffer.undoManager.undo()
        #expect(!harness.buffer.isDirty)
    }

    @Test func replaceAllThenEditAndUndoIsClean() {
        let harness = EditorHarness(text: "old")
        defer { harness.close() }
        harness.type("1")
        harness.finishEvent()
        harness.buffer.replaceAll(with: "new")
        #expect(!harness.buffer.isDirty)
        harness.type("2")
        #expect(harness.buffer.isDirty)
        harness.buffer.undoManager.undo()
        #expect(harness.buffer.text == "new")
        #expect(!harness.buffer.isDirty)
    }

    @Test func undoAfterSaveIsDirty() {
        let harness = EditorHarness(text: "x")
        defer { harness.close() }
        harness.type("a")
        harness.buffer.markSaved()
        harness.buffer.undoManager.undo()
        #expect(harness.buffer.text == "x")
        #expect(harness.buffer.isDirty)
    }

    @Test func replaceAllKeepsSelectionClampedClearsUndoAndIsClean() {
        let harness = EditorHarness(text: "0123456789\nabcdef")
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: 12, length: 3))
        harness.type("Z")
        #expect(harness.buffer.undoManager.canUndo)
        harness.textView.setSelectedRange(NSRange(location: 8, length: 5))
        let countBefore = harness.buffer.changeCount

        harness.buffer.replaceAll(with: "short\nfile")

        #expect(harness.buffer.text == "short\nfile")
        #expect(harness.textView.selectedRange() == NSRange(location: 8, length: 2))
        #expect(!harness.buffer.undoManager.canUndo)
        #expect(!harness.buffer.isDirty)
        #expect(harness.buffer.changeCount == countBefore)
        #expect(harness.buffer.lineCount == 2)
    }

    @Test func replaceAllWithShorterTextMovesCaretToEnd() {
        let harness = EditorHarness(text: "0123456789")
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: 9, length: 0))
        harness.buffer.replaceAll(with: "abc")
        #expect(harness.textView.selectedRange() == NSRange(location: 3, length: 0))
    }

    @Test func replaceAllKeepsFontAndColor() throws {
        let harness = EditorHarness(text: "abc")
        defer { harness.close() }
        harness.buffer.replaceAll(with: "xyz")
        let storage = harness.buffer.storage
        let font = try #require(storage.attribute(.font, at: 1, effectiveRange: nil) as? NSFont)
        #expect(font.isFixedPitch)
        let color = storage.attribute(.foregroundColor, at: 1, effectiveRange: nil) as? NSColor
        #expect(color == NSColor(TestPalette.palette.foreground))
    }
}
