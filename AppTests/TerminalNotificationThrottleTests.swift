import Foundation
@testable import Kite
import Testing

/// Step 50 W4: at most one notification per tab per interval; triggers inside it fold into one flushed when it ends.
struct TerminalNotificationThrottleTests {
    private let start = ContinuousClock.now
    private let tab = UUID()
    private let other = UUID()

    private func throttle() -> TerminalNotificationThrottle<String> {
        TerminalNotificationThrottle(interval: .seconds(10))
    }

    @Test func theFirstPostsAndTheNextInsideTheWindowFoldIntoOneFlush() {
        var throttle = throttle()
        #expect(throttle.offer("a", for: tab, now: start) == .postNow)
        #expect(throttle.offer("b", for: tab, now: start + .seconds(3)) == .folded(flushAfter: .seconds(7)))
        #expect(throttle.offer("c", for: tab, now: start + .seconds(5)) == .folded(flushAfter: nil))
        #expect(throttle.takeDue(for: tab, now: start + .seconds(9)) == nil, "too early")
        #expect(throttle.takeDue(for: tab, now: start + .seconds(10)) == "c", "the latest")
        #expect(throttle.takeDue(for: tab, now: start + .seconds(30)) == nil, "posted once")
        #expect(
            throttle.offer("d", for: tab, now: start + .seconds(15)) == .folded(flushAfter: .seconds(5)),
            "the flush counts as a post"
        )
    }

    @Test func aTabAfterTheWindowPostsAtOnce() {
        var throttle = throttle()
        _ = throttle.offer("a", for: tab, now: start)
        #expect(throttle.offer("b", for: tab, now: start + .seconds(10)) == .postNow)
    }

    @Test func tabsAreLimitedApart() {
        var throttle = throttle()
        _ = throttle.offer("a", for: tab, now: start)
        #expect(throttle.offer("b", for: other, now: start) == .postNow)
    }

    @Test func aSeenTabDropsItsHeldItemButKeepsTheLimit() {
        var throttle = throttle()
        _ = throttle.offer("a", for: tab, now: start)
        _ = throttle.offer("b", for: tab, now: start + .seconds(1))
        throttle.dropPending(for: tab)
        #expect(throttle.takeDue(for: tab, now: start + .seconds(10)) == nil)
        #expect(throttle.offer("c", for: tab, now: start + .seconds(5)) != .postNow)
    }

    @Test func aClosedTabIsForgotten() {
        var throttle = throttle()
        _ = throttle.offer("a", for: tab, now: start)
        throttle.forget(tab)
        #expect(throttle.offer("b", for: tab, now: start + .seconds(1)) == .postNow)
    }
}
