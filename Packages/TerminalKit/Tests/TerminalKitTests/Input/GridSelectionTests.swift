import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// Selection with the mouse on the real view (brief T11 B test 4, TE-IN-09): drag, double-click word, triple-click
/// logical line, ⌥-drag rectangle, Shift-click extend, plain click clears, selection across the scrollback, and
/// auto-scroll while dragging below the view.
@MainActor
struct GridSelectionTests {
    @Test func dragSelectsCharacters() throws {
        let harness = try GridMouseHarness()
        harness.feed("hello world")
        try harness.drag(from: (0.2, 0.5), through: [(2.6, 0.5), (4.8, 0.5)])
        #expect(harness.copiedText() == "hello")
    }

    @Test func dragBackwardsSelectsTheSameCells() throws {
        let harness = try GridMouseHarness()
        harness.feed("hello world")
        try harness.drag(from: (11, 0.5), through: [(6.2, 0.5)])
        #expect(harness.copiedText() == "world")
    }

    @Test func doubleClickSelectsAVietnameseWord() throws {
        let harness = try GridMouseHarness()
        harness.feed("xin chào Việt Nam")
        try harness.click(column: 10.5, row: 0.5, clickCount: 2)
        #expect(harness.copiedText() == "Việt")
        try harness.click(column: 5.5, row: 0.5, clickCount: 2)
        #expect(harness.copiedText() == "chào")
    }

    @Test func tripleClickSelectsTheWholeWrappedLine() throws {
        let harness = try GridMouseHarness()
        let columns = harness.gridColumns
        let words = (0 ..< columns).map { "w\($0)" }.joined(separator: " ")
        try #require(words.count > columns)
        harness.feed("prompt\r\n" + words + "\r\nnext")
        try harness.click(column: 2.5, row: 2.5, clickCount: 3)
        #expect(harness.copiedText() == words)
    }

    @Test func optionDragSelectsARectangle() throws {
        let harness = try GridMouseHarness()
        harness.feed("abcd\r\nefgh\r\nijkl")
        try harness.drag(from: (1, 0.5), through: [(2, 1.5), (3, 2.5)], modifiers: .option)
        #expect(harness.copiedText() == "bc\nfg\njk")
        #expect(harness.view.selection?.isRectangular == true)
    }

    @Test func shiftClickExtendsTheSelection() throws {
        let harness = try GridMouseHarness()
        harness.feed("hello world")
        try harness.click(column: 0.2, row: 0.5)
        try harness.click(column: 4.8, row: 0.5, modifiers: .shift)
        #expect(harness.copiedText() == "hello")
        try harness.click(column: 11, row: 0.5, modifiers: .shift)
        #expect(harness.copiedText() == "hello world")
    }

    @Test func shiftClickExtendsAWordSelectionByWords() throws {
        let harness = try GridMouseHarness()
        harness.feed("one two three")
        try harness.click(column: 1.5, row: 0.5, clickCount: 2)
        try harness.click(column: 9.5, row: 0.5, modifiers: .shift)
        #expect(harness.copiedText() == "one two three")
    }

    @Test func plainClickClearsTheSelection() throws {
        let harness = try GridMouseHarness()
        harness.feed("hello world")
        try harness.drag(from: (0, 0.5), through: [(5, 0.5)])
        #expect(harness.view.hasSelection)
        try harness.click(column: 7.5, row: 0.5)
        #expect(!harness.view.hasSelection)
        #expect(harness.copiedText() == nil)
    }

    @Test func selectionAcrossTheScrollbackCopiesBothParts() throws {
        let harness = try GridMouseHarness()
        harness.feedLines(60)
        harness.scroll(lines: 5)
        let texts = harness.drawnTexts
        // View rows 0…4 are scrollback lines, rows 5… are screen rows.
        let columns = Double(harness.gridColumns)
        try harness.drag(from: (0, 3.5), through: [(columns, 6.5)])
        #expect(harness.copiedText() == texts[3 ... 6].joined(separator: "\n"))
        let selection = try #require(harness.view.selection)
        #expect(selection.start.line < harness.view.viewport.lines.screenFirstLine)
        #expect(selection.end.line >= harness.view.viewport.lines.screenFirstLine)
    }

    @Test func dragBelowTheViewAutoScrollsUntilMouseUp() throws {
        let harness = try GridMouseHarness()
        harness.feedLines(60)
        harness.scroll(lines: 10)
        let rows = Double(harness.gridRows)
        try harness.view.mouseDown(with: harness.mouseEvent(.leftMouseDown, column: 2, row: 0.5))
        try harness.view.mouseDragged(with: harness.mouseEvent(.leftMouseDragged, column: 2, row: rows + 2.5))
        #expect(harness.view.isAutoScrolling)
        harness.view.autoScrollTimerDidFire()
        // 2.5 cell heights below the edge: 1 + 2 lines per tick.
        #expect(harness.view.viewport.scrollOffset == 7)
        let selection = try #require(harness.view.selection)
        #expect(selection.end.line == harness.view.viewport.topLine + harness.gridRows - 1)
        try harness.view.mouseUp(with: harness.mouseEvent(.leftMouseUp, column: 2, row: rows + 2.5))
        #expect(!harness.view.isAutoScrolling)
        #expect(harness.view.mouse.autoScrollTimer == nil)
        #expect(harness.view.hasSelection)
    }

    @Test func dragBackInsideStopsAutoScroll() throws {
        let harness = try GridMouseHarness()
        harness.feedLines(60)
        harness.scroll(lines: 10)
        try harness.view.mouseDown(with: harness.mouseEvent(.leftMouseDown, column: 2, row: 3.5))
        try harness.view.mouseDragged(with: harness.mouseEvent(.leftMouseDragged, column: 2, row: -1.5))
        #expect(harness.view.isAutoScrolling)
        harness.view.autoScrollTimerDidFire()
        #expect(harness.view.viewport.scrollOffset == 12)
        try harness.view.mouseDragged(with: harness.mouseEvent(.leftMouseDragged, column: 2, row: 1.5))
        #expect(!harness.view.isAutoScrolling)
        try harness.view.mouseUp(with: harness.mouseEvent(.leftMouseUp, column: 2, row: 1.5))
    }

    @Test func noTimerWithoutADrag() throws {
        let harness = try GridMouseHarness()
        harness.feed("hello")
        try harness.drag(from: (0, 0.5), through: [(3, 0.5)])
        #expect(!harness.view.isAutoScrolling)
    }
}
