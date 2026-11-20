import CoreKit
@testable import TerminalKit
import Testing

/// The scrollback keys on `TerminalViewport` without a view (KX-03): a page is the screen less one line, clamped at
/// the oldest line and at live; top and bottom; nothing on the alternate screen; a paged-up view keeps its top line
/// while output arrives.
struct TerminalViewportMoveTests {
    /// 10 rows under `scrollback` lines (the screen's first line is the scrollback's length).
    private static func viewport(scrollback: Int = 30, rows: Int = 10, alternate: Bool = false) -> TerminalViewport {
        var viewport = TerminalViewport()
        viewport.update(lines(scrollback: scrollback, rows: rows, alternate: alternate))
        return viewport
    }

    private static func lines(scrollback: Int, rows: Int = 10, alternate: Bool = false) -> TerminalLineNumbers {
        TerminalLineNumbers(
            screenFirstLine: scrollback, firstLineNumber: 0, scrollbackCount: scrollback,
            isAlternateScreen: alternate, rows: rows
        )
    }

    @Test func aPageIsTheScreenLessOneLineAndNeverLessThanOne() {
        #expect(TerminalKitLimits.scrollbackPageOverlapLines == 1)
        #expect(TerminalViewport.pageLines(rows: 10) == 9)
        #expect(TerminalViewport.pageLines(rows: 2) == 1)
        #expect(TerminalViewport.pageLines(rows: 1) == 1)
        #expect(TerminalViewport.pageLines(rows: 0) == 1)
    }

    @Test func pageUpGoesOneScreenUpAndStopsAtTheOldestLine() {
        var viewport = Self.viewport()
        let moved1 = viewport.move(.pageUp)
        #expect(moved1)
        #expect(viewport.topLine == 21)
        let moved2 = viewport.move(.pageUp)
        #expect(moved2)
        let moved3 = viewport.move(.pageUp)
        #expect(moved3)
        #expect(viewport.topLine == 3)
        let moved4 = viewport.move(.pageUp)
        #expect(moved4, "the last page is short")
        #expect(viewport.topLine == 0)
        let moved5 = viewport.move(.pageUp)
        #expect(!moved5, "at the oldest line nothing moves")
        #expect(viewport.topLine == 0)
    }

    @Test func pageDownGoesBackOneScreenAndStopsAtLive() {
        var viewport = Self.viewport()
        let moved6 = viewport.move(.pageDown)
        #expect(!moved6, "live: nothing below")
        viewport.move(.top)
        let moved7 = viewport.move(.pageDown)
        #expect(moved7)
        #expect(viewport.topLine == 9)
        let moved8 = viewport.move(.pageDown)
        #expect(moved8)
        let moved9 = viewport.move(.pageDown)
        #expect(moved9)
        #expect(viewport.topLine == 27)
        let moved10 = viewport.move(.pageDown)
        #expect(moved10, "the last page is short")
        #expect(viewport.isAtBottom)
        #expect(viewport.topLine == 30)
        let moved11 = viewport.move(.pageDown)
        #expect(!moved11)
    }

    @Test func topAndBottom() {
        var viewport = Self.viewport()
        let moved12 = viewport.move(.bottom)
        #expect(!moved12, "already live")
        let moved13 = viewport.move(.top)
        #expect(moved13)
        #expect(viewport.topLine == 0)
        #expect(viewport.scrollOffset == 30)
        let moved14 = viewport.move(.top)
        #expect(!moved14, "already at the top")
        viewport.move(.pageDown)
        let moved15 = viewport.move(.top)
        #expect(moved15, "from inside the scrollback")
        #expect(viewport.topLine == 0)
        let moved16 = viewport.move(.bottom)
        #expect(moved16)
        #expect(viewport.isAtBottom)
    }

    @Test func withoutScrollbackNothingMoves() {
        var viewport = Self.viewport(scrollback: 0)
        for move in TerminalScrollbackMove.allCases {
            let moved17 = viewport.move(move)
            #expect(!moved17, "\(move)")
            #expect(viewport.isAtBottom)
        }
    }

    @Test func onTheAlternateScreenNothingMoves() {
        var viewport = Self.viewport(alternate: true)
        for move in TerminalScrollbackMove.allCases {
            let moved18 = viewport.move(move)
            #expect(!moved18, "\(move)")
            #expect(viewport.isAtBottom)
        }
    }

    @Test func aPagedUpViewKeepsItsTopLineWhileOutputArrives() {
        var viewport = Self.viewport()
        viewport.move(.pageUp)
        viewport.update(Self.lines(scrollback: 45))
        #expect(viewport.topLine == 21)
        #expect(viewport.scrollOffset == 24)
        let moved19 = viewport.move(.pageUp)
        #expect(moved19, "a page from where the view stayed")
        #expect(viewport.topLine == 12)
        let moved20 = viewport.move(.bottom)
        #expect(moved20)
        #expect(viewport.topLine == 45)
    }
}
