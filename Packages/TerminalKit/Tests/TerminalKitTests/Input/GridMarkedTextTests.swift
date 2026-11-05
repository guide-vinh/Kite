import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// Marked text (TE-IN-01, TE-REN-10): kept in the view, never sent until committed; ranges count from the view's
/// insertion point; while composing, keys belong to the input method.
@MainActor
struct GridMarkedTextTests {
    private static let none = GridInputHarness.noReplacement

    @Test func markedTextIsNotSentAndReportsItsRanges() throws {
        let harness = try GridInputHarness()
        harness.view.insertText("ab", replacementRange: Self.none)
        harness.clearBytes()
        harness.view.setMarkedText("a", selectedRange: NSRange(location: 1, length: 0), replacementRange: Self.none)
        #expect(harness.bytes.isEmpty)
        #expect(harness.view.hasMarkedText())
        #expect(harness.view.markedRange() == NSRange(location: 2, length: 1))
        #expect(harness.view.selectedRange() == NSRange(location: 3, length: 0))
    }

    @Test func withoutMarkedTextTheMarkedRangeIsNotFound() throws {
        let harness = try GridInputHarness()
        #expect(!harness.view.hasMarkedText())
        #expect(harness.view.markedRange() == NSRange(location: NSNotFound, length: 0))
        #expect(harness.view.selectedRange() == NSRange(location: 0, length: 0))
    }

    @Test func unmarkTextCommitsTheMarkedTextOnce() throws {
        let harness = try GridInputHarness()
        harness.view.setMarkedText("â", selectedRange: NSRange(location: 1, length: 0), replacementRange: Self.none)
        harness.view.unmarkText()
        #expect(harness.bytes == [0xC3, 0xA2])
        #expect(!harness.view.hasMarkedText())
        harness.view.unmarkText()
        #expect(harness.bytes == [0xC3, 0xA2])
    }

    @Test func insertThenUnmarkSendsOnce() throws {
        let harness = try GridInputHarness()
        harness.view.setMarkedText("a", selectedRange: NSRange(location: 1, length: 0), replacementRange: Self.none)
        harness.view.insertText("â", replacementRange: Self.none)
        harness.view.unmarkText()
        #expect(harness.bytes == [0xC3, 0xA2])
    }

    @Test func emptyMarkedTextRemovesTheCompositionWithoutSending() throws {
        let harness = try GridInputHarness()
        harness.view.setMarkedText("a", selectedRange: NSRange(location: 1, length: 0), replacementRange: Self.none)
        harness.view.setMarkedText("", selectedRange: NSRange(location: 0, length: 0), replacementRange: Self.none)
        #expect(!harness.view.hasMarkedText())
        harness.view.unmarkText()
        #expect(harness.bytes.isEmpty)
    }

    @Test func keyDownWhileComposingIsNotEncodedDirectly() throws {
        let harness = try GridInputHarness()
        harness.view.setMarkedText("a", selectedRange: NSRange(location: 1, length: 0), replacementRange: Self.none)
        try harness.keyDown("\u{F702}", keyCode: 123, modifiers: [.numericPad, .function])
        try harness.keyDown("\u{1B}", keyCode: 53)
        #expect(!harness.bytes.contains(0x1B))
    }

    @Test func markedTextIsNotInTheEnginesRows() throws {
        let harness = try GridInputHarness()
        harness.feed("x")
        harness.view.setMarkedText("â", selectedRange: NSRange(location: 1, length: 0), replacementRange: Self.none)
        harness.feed("y")
        let rows = harness.view.rows
        #expect(rows.count == harness.engine.gridSize.rows)
        #expect(rows[0].row.cells.prefix(2).map(\.scalar) == ["x", "y"])
        #expect(!rows.contains { $0.row.cells.contains { $0.scalar == "â" } })
    }

    @Test func cursorIsDrawnAfterTheMarkedText() throws {
        let harness = try GridInputHarness()
        harness.feed("\u{1B}[2;3H")
        harness.view.setMarkedText("ab", selectedRange: NSRange(location: 2, length: 0), replacementRange: Self.none)
        let state = try #require(harness.view.cursorDrawState)
        #expect(state.position == TerminalCursorPosition(row: 1, column: 4))
        #expect(harness.view.markedTextDrawState == TerminalMarkedTextDrawState(
            text: "ab", position: TerminalCursorPosition(row: 1, column: 2)
        ))
    }
}
