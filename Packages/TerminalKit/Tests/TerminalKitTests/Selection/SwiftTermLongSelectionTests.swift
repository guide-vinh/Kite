import AppKit
@testable import TerminalKit
import Testing

/// Brief SEL1, symptom 3: long selections on the SwiftTerm engine. Scrolling output moves the selection with its text
/// (also once the scrollback is full and old lines are dropped), a selection whose lines leave the buffer is cleared,
/// Shift-click extends, a drag past the top edge scrolls, and a soft-wrapped line copies as one line.
@MainActor
struct SwiftTermLongSelectionTests {
    private static let scrollback = 20

    private func numberedLines(_ range: ClosedRange<Int>) -> String {
        range.map { "\r\nline \($0)" }.joined()
    }

    @Test func scrollingOutputKeepsTheSelectedText() async throws {
        let harness = try SwiftTermSelectionHarness()
        harness.output(ClaudeLikeOutput.firstFrame())
        try harness.drag(from: (0.5, 0.5), through: [(10.0, 0.5)])
        harness.output(numberedLines(1 ... 12))
        harness.settle()
        #expect(harness.selection == "alpha beta")
    }

    /// At the scrollback cap every new line drops the oldest one and SwiftTerm's row numbers shift under the selection.
    @Test func selectionMovesWithTextAtTheScrollbackCap() async throws {
        let harness = try SwiftTermSelectionHarness()
        harness.view.getTerminal().changeScrollback(Self.scrollback)
        harness.output("first" + numberedLines(1 ... 60))
        try harness.drag(from: (0.5, 2.5), through: [(7.0, 2.5)])
        let selected = try #require(harness.selection)
        #expect(selected.hasPrefix("line "))
        harness.output(numberedLines(61 ... 63))
        harness.settle()
        #expect(harness.selection == selected)
    }

    @Test func selectionScrolledOutOfTheBufferIsCleared() async throws {
        let harness = try SwiftTermSelectionHarness()
        harness.view.getTerminal().changeScrollback(Self.scrollback)
        harness.output(ClaudeLikeOutput.firstFrame())
        try harness.drag(from: (0.5, 0.5), through: [(5.0, 0.5)])
        #expect(harness.selection == "alpha")
        harness.output(numberedLines(1 ... 80))
        harness.settle()
        #expect(harness.selection == nil)
    }

    @Test func shiftClickExtendsAcrossLines() throws {
        let harness = try SwiftTermSelectionHarness()
        harness.output(ClaudeLikeOutput.firstFrame())
        try harness.click(column: 1.5, row: 0.5, clicks: 2)
        #expect(harness.selection == "alpha")
        try harness.click(column: 6.0, row: 1.5, modifiers: .shift)
        let extended = try #require(harness.selection)
        #expect(extended.hasPrefix("alpha beta gamma"))
        #expect(extended.contains("\nsecond"))
    }

    @Test func softWrappedLineCopiesAsOneLine() throws {
        let harness = try SwiftTermSelectionHarness()
        let columns = harness.view.getTerminal().cols
        let long = String(repeating: "x", count: columns) + "tail"
        harness.output(long + "\r\nnext")
        try harness.drag(from: (0.5, 0.5), through: [(4.0, 1.5)])
        #expect(harness.selection == long)
    }

    @Test func dragPastTheTopEdgeScrollsBack() throws {
        let harness = try SwiftTermSelectionHarness()
        harness.output("first" + numberedLines(1 ... 60))
        let terminal = harness.view.getTerminal()
        let before = terminal.getTopVisibleRow()
        try harness.press(column: 0.5, row: 3.5)
        try harness.dragTo(column: 0.5, row: -2.0)
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        try harness.release(column: 0.5, row: -2.0)
        #expect(terminal.getTopVisibleRow() < before)
        let selected = try #require(harness.selection)
        #expect(selected.split(separator: "\n").count > terminal.rows / 2)
    }
}
