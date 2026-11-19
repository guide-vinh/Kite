import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// Brief KE-A, long selections on the Kite engine: scrolling output keeps the selection on its text (also at the
/// scrollback cap, where old lines are dropped), and a selection whose first line leaves the buffer is cleared.
@MainActor
struct GridLongSelectionTests {
    /// The smallest scrollback the engine keeps; the tests fill it past the cap.
    private static let scrollback = TerminalDefaults.minScrollbackLines

    private func numberedLines(_ range: ClosedRange<Int>) -> String {
        range.map { "\r\nline \($0)" }.joined()
    }

    @Test func scrollingOutputKeepsTheSelectedText() throws {
        let harness = try GridMouseHarness()
        harness.feed(ClaudeLikeOutput.firstFrame())
        try harness.drag(from: (0.2, 0.5), through: [(10.0, 0.5)])
        harness.feed(numberedLines(1 ... 40))
        #expect(harness.copiedText() == "alpha beta")
    }

    @Test func selectionMovesWithTextAtTheScrollbackCap() throws {
        let harness = try GridMouseHarness(scrollbackLines: Self.scrollback)
        harness.feed("first" + numberedLines(1 ... Self.scrollback + 60))
        try harness.drag(from: (0.2, 2.5), through: [(7.0, 2.5)])
        let selected = try #require(harness.copiedText())
        #expect(selected.hasPrefix("line "))
        let next = Self.scrollback + 61
        harness.feed(numberedLines(next ... next + 2))
        #expect(harness.engine.reader().firstLineNumber > 0)
        #expect(harness.copiedText() == selected)
    }

    @Test func selectionScrolledOutOfTheBufferIsCleared() throws {
        let harness = try GridMouseHarness(scrollbackLines: Self.scrollback)
        harness.feed(ClaudeLikeOutput.firstFrame())
        try harness.drag(from: (0.2, 0.5), through: [(5.0, 0.5)])
        #expect(harness.copiedText() == "alpha")
        harness.feed(numberedLines(1 ... Self.scrollback + 80))
        #expect(harness.view.selection == nil)
    }

    /// A row edited and then scrolled into the scrollback within one frame is not reported dirty; its text is
    /// compared once when it leaves the screen.
    @Test func lineEditedThenScrolledOutIsJudged() throws {
        let harness = try GridMouseHarness()
        harness.feed(ClaudeLikeOutput.firstFrame())
        try harness.drag(from: (0.2, 0.5), through: [(5.0, 0.5)])
        let bottom = "\u{1B}[\(harness.gridRows);1H"
        harness.feed("\u{1B}[1;1Hzzzzz" + bottom + numberedLines(1 ... harness.gridRows + 5))
        harness.passSelectionCheckDelay()
        #expect(harness.view.selection == nil)
    }
}
