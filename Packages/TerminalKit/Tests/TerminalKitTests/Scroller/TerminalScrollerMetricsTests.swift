import AppKit
@testable import TerminalKit
import Testing

/// The scroller metrics from the grid's viewport (brief TS test 2): top, bottom, middle,
/// no scrollback.
@MainActor
struct TerminalScrollerMetricsTests {
    private static let rows = 24
    private static let scrollback = 100

    private static func viewport(scrolledUp lines: Int, alternate: Bool = false) -> TerminalViewport {
        var viewport = TerminalViewport()
        viewport.update(TerminalLineNumbers(
            screenFirstLine: scrollback + 7, firstLineNumber: 7, scrollbackCount: scrollback,
            isAlternateScreen: alternate, rows: rows
        ))
        viewport.scroll(by: lines)
        return viewport
    }

    // MARK: - Grid viewport

    @Test func gridAtTheBottom() {
        let metrics = TerminalScrollerMetrics.grid(Self.viewport(scrolledUp: 0))
        #expect(metrics.canScroll)
        #expect(metrics.position == 1)
        #expect(metrics.knobProportion == CGFloat(24) / CGFloat(124))
    }

    @Test func gridAtTheTop() {
        let metrics = TerminalScrollerMetrics.grid(Self.viewport(scrolledUp: Self.scrollback))
        #expect(metrics.position == 0)
        #expect(metrics.knobProportion == CGFloat(24) / CGFloat(124))
    }

    @Test func gridInTheMiddle() {
        let metrics = TerminalScrollerMetrics.grid(Self.viewport(scrolledUp: 25))
        #expect(metrics.position == 0.75)
    }

    @Test func gridWithoutScrollbackOrOnTheAlternateScreen() {
        var empty = TerminalViewport()
        empty.update(TerminalLineNumbers(rows: Self.rows))
        #expect(TerminalScrollerMetrics.grid(empty) == .unscrollable)
        #expect(TerminalScrollerMetrics.grid(Self.viewport(scrolledUp: 0, alternate: true)) == .unscrollable)
    }

    @Test func gridKnobPositionBecomesALineDelta() {
        let bottom = Self.viewport(scrolledUp: 0)
        #expect(TerminalScrollerMetrics.gridScrollDelta(toPosition: 0, in: bottom) == 100)
        #expect(TerminalScrollerMetrics.gridScrollDelta(toPosition: 0.5, in: bottom) == 50)
        #expect(TerminalScrollerMetrics.gridScrollDelta(toPosition: 1, in: bottom) == 0)
        let middle = Self.viewport(scrolledUp: 25)
        #expect(TerminalScrollerMetrics.gridScrollDelta(toPosition: 1, in: middle) == -25)
        #expect(TerminalScrollerMetrics.gridScrollDelta(toPosition: -3, in: middle) == 75, "clamped to the top")
    }

}
