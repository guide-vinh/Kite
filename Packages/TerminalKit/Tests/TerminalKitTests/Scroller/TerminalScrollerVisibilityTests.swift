import AppKit
@testable import TerminalKit
import Testing

/// The visibility policy of the overlay scroller (brief TS test 1) and its knob style.
@MainActor
struct TerminalScrollerVisibilityTests {
    private let start = ContinuousClock.now
    private let delay = TerminalScrollerTiming.fadeDelay

    private func scrollable(_ style: NSScroller.Style = .overlay) -> TerminalScrollerVisibility {
        TerminalScrollerVisibility(style: style, canScroll: true)
    }

    @Test func overlayAtRestIsHidden() {
        #expect(!scrollable().isVisible(at: start))
        #expect(scrollable().hideDeadline == nil)
    }

    @Test func recentScrollIsVisibleUntilTheFadeDelay() {
        var visibility = scrollable()
        visibility.lastActivity = start
        #expect(visibility.isVisible(at: start))
        #expect(visibility.isVisible(at: start + delay - .milliseconds(1)))
        #expect(visibility.hideDeadline == start + delay)
        #expect(!visibility.isVisible(at: start + delay))
        #expect(!visibility.isVisible(at: start + delay * 3))
    }

    @Test func pointerNearTheEdgeIsVisibleWithoutActivity() {
        var visibility = scrollable()
        visibility.isPointerNearEdge = true
        #expect(visibility.isVisible(at: start + delay * 10))
        #expect(visibility.hideDeadline == nil, "the pointer holds it")
    }

    @Test func knobDragIsVisible() {
        var visibility = scrollable()
        visibility.isTracking = true
        visibility.lastActivity = start
        #expect(visibility.isVisible(at: start + delay * 10))
        #expect(visibility.hideDeadline == nil)
    }

    @Test func legacyIsAlwaysVisibleWhenScrollable() {
        let visibility = scrollable(.legacy)
        #expect(visibility.isVisible(at: start))
        #expect(visibility.isVisible(at: start + delay * 10))
        #expect(visibility.hideDeadline == nil)
    }

    @Test(arguments: [NSScroller.Style.overlay, .legacy])
    func nothingToScrollIsHidden(style: NSScroller.Style) {
        var visibility = TerminalScrollerVisibility(style: style, canScroll: false)
        visibility.lastActivity = start
        visibility.isPointerNearEdge = true
        visibility.isTracking = true
        #expect(!visibility.isVisible(at: start))
        #expect(visibility.hideDeadline == nil)
    }

    @Test func knobStyleFollowsTheBackgroundBrightness() {
        #expect(TerminalScrollerVisibility.knobStyle(backgroundLuma: 0.05) == .light)
        #expect(TerminalScrollerVisibility.knobStyle(backgroundLuma: 0.49) == .light)
        #expect(TerminalScrollerVisibility.knobStyle(backgroundLuma: 0.5) == .dark)
        #expect(TerminalScrollerVisibility.knobStyle(backgroundLuma: 0.97) == .dark)
        #expect(TerminalScrollerVisibility.knobStyle(backgroundLuma: nil) == .default)
    }

    @Test func edgeStripIsTheTrailingHoverWidth() {
        let bounds = CGRect(x: 0, y: 0, width: 200, height: 100)
        let edge = TerminalScrollerLayout.edgeHoverWidth
        #expect(TerminalScrollerEdgeTracker.isNearEdge(CGPoint(x: 200 - edge, y: 50), in: bounds))
        #expect(TerminalScrollerEdgeTracker.isNearEdge(CGPoint(x: 199, y: 1), in: bounds))
        #expect(!TerminalScrollerEdgeTracker.isNearEdge(CGPoint(x: 200 - edge - 1, y: 50), in: bounds))
        #expect(!TerminalScrollerEdgeTracker.isNearEdge(CGPoint(x: 199, y: 150), in: bounds), "outside the view")
    }
}
