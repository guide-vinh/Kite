@testable import TerminalKit
import Testing

/// The notification rate limiter alone (brief T15 Scope 3, spec TE-A11Y-03), on a fake clock.
struct TerminalAccessibilityRateLimiterTests {
    private static let interval = TerminalKitTiming.accessibilityNotifyInterval

    @Test func aBurstPostsOnceAtOnceAndOnceTrailing() {
        var limiter = TerminalAccessibilityRateLimiter()
        let start = ContinuousClock.now
        #expect(limiter.request(now: start) == .postNow)
        let trailing = limiter.request(now: start + .milliseconds(2))
        #expect(trailing == .scheduleTrailing(after: Self.interval - .milliseconds(2)))
        for step in 2 ... 50 {
            #expect(limiter.request(now: start + .milliseconds(2 * step)) == .wait)
        }
        limiter.trailingDidFire(now: start + Self.interval)
        #expect(!limiter.isTrailingScheduled)
        #expect(limiter.lastPost == start + Self.interval)
    }

    @Test func postsAreAtLeastOneIntervalApart() {
        var limiter = TerminalAccessibilityRateLimiter()
        let start = ContinuousClock.now
        #expect(limiter.request(now: start) == .postNow)
        #expect(limiter.request(now: start + Self.interval) == .postNow, "a full interval later: at once")
        let later = start + Self.interval + .milliseconds(100)
        #expect(limiter.request(now: later) == .scheduleTrailing(after: Self.interval - .milliseconds(100)))
        limiter.trailingDidFire(now: start + Self.interval * 2)
        #expect(limiter.request(now: start + Self.interval * 2 + .milliseconds(1)) == .scheduleTrailing(
            after: Self.interval - .milliseconds(1)
        ), "right after the trailing post: the next waits a full interval")
    }
}
