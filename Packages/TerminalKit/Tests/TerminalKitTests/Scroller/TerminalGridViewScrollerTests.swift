import AppKit
@testable import TerminalKit
import Testing

/// The own grid view with the overlay scroller (brief TS test 4): the columns still use the full width, the scroller
/// is present, overlay-styled and hidden at rest, and scrolling the viewport reveals it with the right position and
/// proportion; the knob scrolls the viewport.
@MainActor
struct TerminalGridViewScrollerTests {
    private final class Clock {
        var now = ContinuousClock.now
    }

    private func harness() throws -> GridMouseHarness {
        let harness = try GridMouseHarness()
        harness.view.overlayScroller.preferredStyle = { .overlay }
        return harness
    }

    @Test func columnsUseTheFullWidthAndTheScrollerIsHiddenAtRest() throws {
        let harness = try harness()
        let view = harness.view
        let cellWidth = view.renderer.metrics.cellWidth
        #expect(harness.gridColumns == Int(view.bounds.width / cellWidth))
        harness.feedLines(ScrollerTestSupport.scrollbackLines)
        let scroller = view.overlayScroller
        #expect(view.subviews.filter { $0 is TerminalOverlayScroller }.count == 1, "one scroller, reused")
        #expect(scroller.scrollerStyle == .legacy, "knob-only drawing; Kite does the overlay fading")
        #expect(scroller.frame.maxX == view.bounds.maxX)
        #expect(scroller.frame.width == ScrollerTestSupport.scrollerWidth)
        #expect(scroller.metrics.canScroll)
        #expect(!scroller.isRevealed, "output does not reveal it")
        #expect(scroller.isHidden)
        #expect(scroller.alphaValue == 0)
        #expect(harness.gridColumns == Int(view.bounds.width / cellWidth), "unchanged by the scroller")
    }

    @Test func scrollingTheViewportRevealsTheScroller() throws {
        let harness = try harness()
        let view = harness.view
        let clock = Clock()
        view.overlayScroller.now = { clock.now }
        harness.feedLines(ScrollerTestSupport.scrollbackLines)
        let scrollback = view.viewport.lines.scrollbackCount
        let rows = view.viewport.lines.rows
        #expect(scrollback > 10)
        view.scrollViewport(by: 10)
        let scroller = view.overlayScroller
        #expect(scroller.isRevealed)
        #expect(!scroller.isHidden)
        #expect(scroller.doubleValue == Double(scrollback - 10) / Double(scrollback))
        #expect(scroller.knobProportion == CGFloat(rows) / CGFloat(rows + scrollback))
        clock.now += TerminalScrollerTiming.fadeDelay
        scroller.refresh()
        #expect(!scroller.isRevealed, "faded after the delay")
        view.scrollViewportToBottom()
        #expect(scroller.isRevealed, "returning to the bottom is a scroll")
        #expect(scroller.doubleValue == 1)
    }

    @Test func knobMoveScrollsTheViewport() throws {
        let harness = try harness()
        let view = harness.view
        harness.feedLines(ScrollerTestSupport.scrollbackLines)
        let scrollback = view.viewport.lines.scrollbackCount
        view.overlayScroller.onKnobMove?(0)
        #expect(view.viewport.scrollOffset == scrollback)
        view.overlayScroller.onKnobMove?(1)
        #expect(view.viewport.isAtBottom)
    }

    @Test func knobStyleFollowsTheTheme() throws {
        let light = try GridMouseHarness(variant: .light)
        let dark = try GridMouseHarness(variant: .dark)
        light.view.overlayScroller.refresh()
        dark.view.overlayScroller.refresh()
        #expect(light.view.overlayScroller.knobStyle == .dark)
        #expect(dark.view.overlayScroller.knobStyle == .light)
    }
}
