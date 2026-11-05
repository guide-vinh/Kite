import AppKit
@testable import TerminalKit
import Testing

/// The scroller metrics from SwiftTerm's values and from the grid's viewport (brief TS test 2): top, bottom, middle,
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

    // MARK: - Pure, from SwiftTerm's values

    @Test func swiftTermValuesPassThroughClamped() {
        let middle = TerminalScrollerMetrics.swiftTerm(canScroll: true, scrollPosition: 0.25, thumbSize: 0.3)
        #expect(middle == TerminalScrollerMetrics(canScroll: true, position: 0.25, knobProportion: 0.3))
        let tiny = TerminalScrollerMetrics.swiftTerm(canScroll: true, scrollPosition: 1.5, thumbSize: 0)
        #expect(tiny.position == 1)
        #expect(tiny.knobProportion == TerminalScrollerLayout.minimumKnobProportion)
        let none = TerminalScrollerMetrics.swiftTerm(canScroll: false, scrollPosition: 0, thumbSize: 1)
        #expect(none == .unscrollable)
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

    // MARK: - Hosted SwiftTerm values

    @Test func swiftTermViewTopBottomMiddleAndNoScrollback() throws {
        let hosted = try ScrollerTestSupport.hostedSwiftTerm()
        defer { hosted.window.close() }
        let view = hosted.view
        #expect(view.overlayScroller.metrics == .unscrollable, "no scrollback yet")
        view.feed(text: ScrollerTestSupport.lines(ScrollerTestSupport.scrollbackLines))
        let rows = view.getTerminal().rows
        // N lines ending in CR LF leave the cursor on line N + 1, so the buffer holds N + 1 lines.
        let maxTop = ScrollerTestSupport.scrollbackLines + 1 - rows
        let bottom = view.overlayScroller.metrics
        #expect(bottom.canScroll)
        #expect(bottom.position == 1)
        #expect(abs(bottom.knobProportion - CGFloat(rows) / CGFloat(rows + maxTop)) < 0.000_1)
        view.scroll(toPosition: 0)
        #expect(view.overlayScroller.metrics.position == 0)
        view.scrollTo(row: maxTop / 2)
        #expect(abs(view.overlayScroller.metrics.position - Double(maxTop / 2) / Double(maxTop)) < 0.000_1)
    }
}
