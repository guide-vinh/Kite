import Foundation
@testable import TerminalKit
import Testing

/// The "new output below" state (brief KX-05), pure: a 10-row screen under 100 scrollback lines.
struct TerminalNewOutputIndicatorTests {
    private static let rows = 10

    private static func lines(scrollback: Int = 100, alternate: Bool = false) -> TerminalLineNumbers {
        TerminalLineNumbers(
            screenFirstLine: scrollback, scrollbackCount: scrollback, isAlternateScreen: alternate, rows: rows
        )
    }

    /// A viewport `offset` lines up.
    private static func viewport(offset: Int) -> TerminalViewport {
        var viewport = TerminalViewport()
        viewport.update(lines())
        viewport.scroll(by: offset)
        return viewport
    }

    @Test func outputBelowAScrolledUpViewShowsIt() {
        var state = TerminalNewOutputIndicator()
        // 3 lines up: screen rows 7, 8, 9 are below the view.
        let changed1 = state.noteOutput(
            changedRows: [9], addedLines: false, wasAtBottom: false, viewport: Self.viewport(offset: 3)
        )
        #expect(changed1)
        #expect(state.isShown)
        let changed2 = state.noteOutput(
            changedRows: [9], addedLines: true, wasAtBottom: false, viewport: Self.viewport(offset: 3)
        )
        #expect(!changed2, "already shown: no change to apply")
    }

    @Test func newLinesShowItWhateverRowsChanged() {
        var state = TerminalNewOutputIndicator()
        let changed3 = state.noteOutput(
            changedRows: [], addedLines: true, wasAtBottom: false, viewport: Self.viewport(offset: 20)
        )
        #expect(changed3)
    }

    @Test func aChangeInViewDoesNotShowIt() {
        var state = TerminalNewOutputIndicator()
        // 3 lines up: screen rows 0 … 6 are still in view.
        let changed4 = state.noteOutput(
            changedRows: [0, 6], addedLines: false, wasAtBottom: false, viewport: Self.viewport(offset: 3)
        )
        #expect(!changed4)
        #expect(!state.isShown)
    }

    @Test func outputWhileAtTheBottomNeverShowsIt() {
        var state = TerminalNewOutputIndicator()
        let changed5 = state.noteOutput(
            changedRows: [9], addedLines: true, wasAtBottom: true, viewport: Self.viewport(offset: 0)
        )
        #expect(!changed5)
        // Output that arrived while live does not count, even when the viewport is scrolled up when it is taken.
        let changed6 = state.noteOutput(
            changedRows: [9], addedLines: true, wasAtBottom: true, viewport: Self.viewport(offset: 5)
        )
        #expect(!changed6)
        #expect(!state.isShown)
    }

    @Test func reachingTheBottomClearsIt() {
        var state = TerminalNewOutputIndicator()
        state.noteOutput(changedRows: [9], addedLines: true, wasAtBottom: false, viewport: Self.viewport(offset: 30))
        let changed7 = state.follow(Self.viewport(offset: 1))
        #expect(!changed7, "still scrolled up: stays")
        #expect(state.isShown)
        let changed8 = state.follow(Self.viewport(offset: 0))
        #expect(changed8)
        #expect(!state.isShown)
        let changed9 = state.follow(Self.viewport(offset: 0))
        #expect(!changed9, "already hidden")
    }

    @Test func theAlternateScreenClearsAndNeverShowsIt() {
        var state = TerminalNewOutputIndicator()
        state.noteOutput(changedRows: [9], addedLines: true, wasAtBottom: false, viewport: Self.viewport(offset: 30))
        var alternate = Self.viewport(offset: 30)
        alternate.update(Self.lines(alternate: true)) // Clamped to 0: the alternate screen has no scrollback.
        let changed10 = state.noteOutput(changedRows: [0], addedLines: false, wasAtBottom: false, viewport: alternate)
        #expect(changed10)
        #expect(!state.isShown)
        let changed11 = state.noteOutput(changedRows: [9], addedLines: true, wasAtBottom: true, viewport: alternate)
        #expect(!changed11)
        #expect(!state.isShown)
    }
}
