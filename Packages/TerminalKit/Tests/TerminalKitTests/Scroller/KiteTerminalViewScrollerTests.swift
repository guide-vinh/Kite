import AppKit
import SwiftTerm
@testable import TerminalKit
import Testing

/// The SwiftTerm view with Kite's overlay scroller (brief TS test 3): SwiftTerm's own scroller hidden, the grid over
/// the full width (before and after a resize), Kite's scroller overlay-styled and hidden at rest, revealed by a
/// scroll (not by output) and fading after the delay, following the preferred style live.
@MainActor
struct KiteTerminalViewScrollerTests {
    /// A clock the test moves by hand.
    private final class Clock {
        var now = ContinuousClock.now
    }

    /// The "Show scroll bars" setting the test flips.
    private final class StyleSetting {
        var style = NSScroller.Style.legacy
    }

    private func expectFullWidthColumns(_ view: KiteTerminalView, _ label: String) throws {
        let scale = try #require(view.window?.backingScaleFactor)
        let cellWidth = ScrollerTestSupport.swiftTermCellWidth(font: view.font, scale: scale)
        let width = view.frame.width
        let columns = view.getTerminal().cols
        let reservedColumns = Int((width - ScrollerTestSupport.scrollerWidth) / cellWidth)
        #expect(columns == Int(width / cellWidth), "\(label)")
        #expect(columns > reservedColumns, "\(label): wider than with a reserved scroller column")
        #expect(view.getOptimalFrameSize().width == CGFloat(columns) * cellWidth, "\(label): no reserved width")
    }

    @Test func swiftTermScrollerIsHiddenAndTheGridUsesTheFullWidth() throws {
        let hosted = try ScrollerTestSupport.hostedSwiftTerm()
        defer { hosted.window.close() }
        let view = hosted.view
        #expect(view.swiftTermScrollers.count == 1)
        #expect(view.swiftTermScrollers.filter { !$0.isHidden }.isEmpty)
        try expectFullWidthColumns(view, "initial")
        hosted.window.setContentSize(NSSize(width: 517, height: 300))
        #expect(view.frame.width == 517)
        try expectFullWidthColumns(view, "after resize")
        #expect(view.swiftTermScrollers.filter { !$0.isHidden }.isEmpty)
    }

    @Test func overlayScrollerSitsOverTheTrailingEdge() throws {
        let hosted = try ScrollerTestSupport.hostedSwiftTerm()
        defer { hosted.window.close() }
        let scroller = hosted.view.overlayScroller
        #expect(scroller.superview === hosted.view)
        #expect(hosted.view.subviews.last === scroller, "drawn above the content")
        #expect(scroller.scrollerStyle == .legacy, "knob-only drawing; Kite does the overlay fading")
        #expect(scroller.frame.maxX == hosted.view.bounds.maxX)
        #expect(scroller.frame.width == ScrollerTestSupport.scrollerWidth)
        #expect(scroller.frame.height == hosted.view.bounds.height)
        hosted.window.setContentSize(NSSize(width: 517, height: 300))
        #expect(scroller.frame.maxX == 517)
        #expect(scroller.frame.height == 300)
    }

    @Test func hiddenAtRestRevealedByAScrollFadedAfterTheDelay() throws {
        let hosted = try ScrollerTestSupport.hostedSwiftTerm()
        defer { hosted.window.close() }
        let view = hosted.view
        let scroller = view.overlayScroller
        let clock = Clock()
        scroller.now = { clock.now }
        scroller.preferredStyle = { .overlay }
        view.feed(text: ScrollerTestSupport.lines(ScrollerTestSupport.scrollbackLines))
        #expect(scroller.metrics.canScroll)
        #expect(!scroller.isRevealed, "output does not reveal it")
        #expect(scroller.isHidden)
        #expect(scroller.alphaValue == 0)
        #expect(scroller.hitTest(NSPoint(x: 1, y: 1)) == nil, "takes no clicks at rest")

        view.scrollUp(lines: 5)
        #expect(scroller.isRevealed)
        #expect(!scroller.isHidden)
        #expect(scroller.metrics.position < 1)

        view.feed(text: ScrollerTestSupport.lines(3, prefix: "more"))
        clock.now += TerminalScrollerTiming.fadeDelay
        scroller.refresh()
        #expect(!scroller.isRevealed, "faded after the delay; output did not keep it")
    }

    @Test func knobDragScrollsTheTerminal() throws {
        let hosted = try ScrollerTestSupport.hostedSwiftTerm()
        defer { hosted.window.close() }
        let view = hosted.view
        view.feed(text: ScrollerTestSupport.lines(ScrollerTestSupport.scrollbackLines))
        view.overlayScroller.onKnobMove?(0)
        #expect(view.scrollPosition == 0)
        #expect(view.overlayScroller.metrics.position == 0)
        view.overlayScroller.onKnobMove?(1)
        #expect(view.scrollPosition == 1)
    }

    @Test func alwaysStyleKeepsTheKnobAndFollowsTheSettingLive() throws {
        let hosted = try ScrollerTestSupport.hostedSwiftTerm()
        defer { hosted.window.close() }
        let view = hosted.view
        let scroller = view.overlayScroller
        let setting = StyleSetting()
        scroller.preferredStyle = { setting.style }
        view.feed(text: ScrollerTestSupport.lines(ScrollerTestSupport.scrollbackLines))
        #expect(scroller.isRevealed, "Always: visible whenever there is scrollback")
        #expect(scroller.superview === view && scroller.frame.maxX == view.bounds.maxX, "still over the content")
        try expectFullWidthColumns(view, "Always")
        setting.style = .overlay
        NotificationCenter.default.post(name: NSScroller.preferredScrollerStyleDidChangeNotification, object: nil)
        #expect(!scroller.isRevealed, "back to overlay behaviour at once")
    }

    @Test func knobStyleFollowsTheTheme() throws {
        let light = try ScrollerTestSupport.hostedSwiftTerm(variant: .light)
        defer { light.window.close() }
        let dark = try ScrollerTestSupport.hostedSwiftTerm(variant: .dark)
        defer { dark.window.close() }
        light.view.overlayScroller.refresh()
        dark.view.overlayScroller.refresh()
        #expect(light.view.overlayScroller.knobStyle == .dark)
        #expect(dark.view.overlayScroller.knobStyle == .light)
    }
}
