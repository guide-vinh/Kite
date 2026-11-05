import AppKit
@testable import TerminalKit
import Testing

/// Rate-limited `.valueChanged` / `.selectedTextChanged` posts of a real grid view on a fake clock (brief T15 Scope 3,
/// spec TE-A11Y-03).
@MainActor
struct GridAccessibilityNotificationTests {
    private static let interval = TerminalKitTiming.accessibilityNotifyInterval

    @Test func aBurstOfFiftyFramesPostsOneLeadingAndOneTrailingValueChange() throws {
        let host = try RealCycleHost(columns: 40, rows: 5)
        defer { host.close() }
        let probe = AccessibilityProbe(view: host.view)
        host.feed("x")
        #expect(probe.count(.valueChanged) == 1, "the leading edge posts at once")
        for _ in 1 ..< 50 {
            probe.advance(.milliseconds(2))
            host.feed("x")
        }
        #expect(probe.count(.valueChanged) == 1)
        #expect(probe.count(.selectedTextChanged) == 1, "the cursor moved: its own limiter, also leading")
        #expect(probe.pendingCount == 2, "one trailing post per kind")
        #expect(probe.scheduledDelays == [Self.interval - .milliseconds(2), Self.interval - .milliseconds(2)])
        probe.advance(Self.interval)
        probe.runScheduled()
        #expect(probe.count(.valueChanged) == 2)
        #expect(probe.count(.selectedTextChanged) == 2)
        #expect(probe.pendingCount == 0)
    }

    @Test func nothingIsPostedWhenNothingChanged() throws {
        let host = try RealCycleHost(columns: 40, rows: 5)
        defer { host.close() }
        host.feed("ready")
        let probe = AccessibilityProbe(view: host.view)
        probe.advance(.seconds(1))
        host.view.renderNextFrame()
        host.feed("")
        #expect(probe.posts.isEmpty)
        #expect(probe.pendingCount == 0)
    }

    @Test func aSelectionChangePostsSelectedTextChanged() throws {
        let host = try RealCycleHost(columns: 40, rows: 5)
        defer { host.close() }
        host.feed("hello world")
        let probe = AccessibilityProbe(view: host.view)
        probe.advance(.seconds(1)) // past the frame's own posts
        host.view.selectAll(nil)
        #expect(probe.posts == [AccessibilityPost(
            notification: .selectedTextChanged,
            announcement: nil,
            priority: nil
        )])
        host.view.setSelection(nil)
        #expect(probe.pendingCount == 1, "within the interval: one trailing post")
        probe.advance(Self.interval)
        probe.runScheduled()
        #expect(probe.count(.selectedTextChanged) == 2)
    }

    @Test func scrollingTheViewportPostsValueChanged() throws {
        let host = try RealCycleHost(columns: 40, rows: 3)
        defer { host.close() }
        host.feed((0 ..< 6).map { "line \($0)" }.joined(separator: "\r\n"))
        let probe = AccessibilityProbe(view: host.view)
        probe.advance(.seconds(1)) // past the frame's own posts
        host.view.scrollViewport(by: 1)
        #expect(probe.count(.valueChanged) == 1)
        host.view.scrollViewport(by: 0)
        #expect(probe.pendingCount == 0, "a scroll that did not move posts nothing")
    }
}
