@testable import TerminalKit
import Testing

/// `TerminalViewport` without a view (brief T11 B): following output, keeping the top line, clamping.
struct TerminalViewportTests {
    private static func lines(
        screenFirstLine: Int, scrollback: Int, alternate: Bool = false, rows: Int = 10
    ) -> TerminalLineNumbers {
        TerminalLineNumbers(
            screenFirstLine: screenFirstLine,
            firstLineNumber: screenFirstLine - scrollback,
            scrollbackCount: scrollback,
            isAlternateScreen: alternate,
            rows: rows
        )
    }

    @Test func atTheBottomItFollowsOutput() {
        var viewport = TerminalViewport()
        viewport.update(Self.lines(screenFirstLine: 20, scrollback: 20))
        viewport.update(Self.lines(screenFirstLine: 25, scrollback: 25))
        #expect(viewport.isAtBottom)
        #expect(viewport.topLine == 25)
    }

    @Test func scrolledUpItKeepsTheTopLine() {
        var viewport = TerminalViewport()
        viewport.update(Self.lines(screenFirstLine: 20, scrollback: 20))
        let moved1 = viewport.scroll(by: 5)
        #expect(moved1)
        #expect(viewport.topLine == 15)
        viewport.update(Self.lines(screenFirstLine: 27, scrollback: 27))
        #expect(viewport.scrollOffset == 12)
        #expect(viewport.topLine == 15)
    }

    @Test func capDropClampsToTheOldestLine() {
        var viewport = TerminalViewport()
        viewport.update(Self.lines(screenFirstLine: 20, scrollback: 20))
        viewport.scroll(by: 20)
        #expect(viewport.topLine == 0)
        // The cap is 20 lines: 3 more lines drop lines 0…2.
        viewport.update(Self.lines(screenFirstLine: 23, scrollback: 20))
        #expect(viewport.scrollOffset == 20)
        #expect(viewport.topLine == 3)
    }

    @Test func scrollClampsAtBothEnds() {
        var viewport = TerminalViewport()
        viewport.update(Self.lines(screenFirstLine: 8, scrollback: 8))
        let moved1 = viewport.scroll(by: 100)
        #expect(moved1)
        #expect(viewport.scrollOffset == 8)
        let moved2 = viewport.scroll(by: 1)
        #expect(!moved2)
        let moved3 = viewport.scroll(by: -100)
        #expect(moved3)
        #expect(viewport.isAtBottom)
        let moved4 = viewport.scroll(by: -1)
        #expect(!moved4)
    }

    @Test func alternateScreenIsAlwaysAtTheBottom() {
        var viewport = TerminalViewport()
        viewport.update(Self.lines(screenFirstLine: 30, scrollback: 30))
        viewport.scroll(by: 10)
        viewport.update(Self.lines(screenFirstLine: 30, scrollback: 30, alternate: true))
        #expect(viewport.isAtBottom)
        let moved1 = viewport.scroll(by: 3)
        #expect(!moved1)
    }

    @Test func scrollbackClearReturnsToTheBottom() {
        var viewport = TerminalViewport()
        viewport.update(Self.lines(screenFirstLine: 30, scrollback: 30))
        viewport.scroll(by: 10)
        viewport.update(Self.lines(screenFirstLine: 30, scrollback: 0))
        #expect(viewport.isAtBottom)
    }

    @Test func screenRowsShiftDownAndLeaveTheView() {
        var viewport = TerminalViewport()
        viewport.update(Self.lines(screenFirstLine: 30, scrollback: 30, rows: 10))
        viewport.scroll(by: 4)
        #expect(viewport.viewRow(ofScreenRow: 0) == 4)
        #expect(viewport.viewRow(ofScreenRow: 5) == 9)
        #expect(viewport.viewRow(ofScreenRow: 6) == nil)
        let moved1 = viewport.scrollToBottom()
        #expect(moved1)
        #expect(viewport.viewRow(ofScreenRow: 9) == 9)
        let moved2 = viewport.scrollToBottom()
        #expect(!moved2)
    }
}
