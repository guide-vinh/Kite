import AppKit
import CoreKit
@testable import EditorKit
import Testing

/// The save clean-up applied to a buffer: one undoable edit, with and without an editor showing it.
@MainActor
struct SaveCleanupBufferTests {
    private let both = SaveCleanupOptions(trimsTrailingWhitespace: true, ensuresFinalNewline: true)

    @Test func throughTheEditorItIsOneUndoStepAndTheCaretKeepsItsLine() {
        let original = "a  \nbb  \ncc"
        let harness = EditorHarness(text: original)
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: 8, length: 0)) // Line 2 ("bb  "), column 4.
        #expect(harness.buffer.applySaveCleanup(both, lineEnding: .lf))
        #expect(harness.buffer.text == "a\nbb\ncc\n")
        #expect(harness.textView.selectedRange() == NSRange(location: 4, length: 0)) // Line 2, at its end.
        harness.buffer.undoManager.undo()
        #expect(harness.buffer.text == original)
        #expect(!harness.buffer.undoManager.canUndo)
    }

    @Test func undoAfterTypingUndoesOnlyTheCleanup() {
        let harness = EditorHarness(text: "a  ")
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: 0, length: 0))
        harness.type("x")
        harness.finishEvent()
        #expect(harness.buffer.applySaveCleanup(both, lineEnding: .lf))
        harness.finishEvent()
        #expect(harness.buffer.text == "xa\n")
        harness.buffer.undoManager.undo()
        #expect(harness.buffer.text == "xa  ")
        harness.buffer.undoManager.undo()
        #expect(harness.buffer.text == "a  ")
    }

    @Test func withoutAnEditorTheStorageIsEditedWithAnUndoAction() {
        let original = "x \ny\t"
        let buffer = EditorBuffer(text: original)
        #expect(buffer.applySaveCleanup(both, lineEnding: .lf))
        #expect(buffer.text == "x\ny\n")
        #expect(buffer.isDirty)
        buffer.undoManager.undo()
        #expect(buffer.text == original)
        buffer.undoManager.redo()
        #expect(buffer.text == "x\ny\n")
    }

    @Test func cleanTextIsNotEdited() {
        let buffer = EditorBuffer(text: "a\nb\n")
        #expect(!buffer.applySaveCleanup(both, lineEnding: .lf))
        #expect(buffer.changeCount == 0)
        #expect(!buffer.undoManager.canUndo)
        let off = SaveCleanupOptions(trimsTrailingWhitespace: false, ensuresFinalNewline: false)
        let untouched = EditorBuffer(text: "a  ")
        #expect(!untouched.applySaveCleanup(off, lineEnding: .lf))
        #expect(untouched.text == "a  ")
    }

    @Test func aReadOnlyEditorIsNotCleanedUp() {
        let harness = EditorHarness(text: "a  ", configuration: TestPalette.configuration(isEditable: false))
        defer { harness.close() }
        #expect(!harness.buffer.applySaveCleanup(both, lineEnding: .lf))
        #expect(harness.buffer.text == "a  ")
        #expect(harness.buffer.changeCount == 0)
    }
}
