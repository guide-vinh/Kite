import CoreGraphics
@testable import Kite
import Testing

/// Step 50 W5 item 3 (FR-TERM-82): a pill's width follows its title at most once per
/// `Timing.terminalPillWidthInterval`,
/// so a title that changes several times a second (Claude Code's task title) does not make the strip jitter. Pure:
/// the times are passed in.
struct TerminalPillWidthThrottleTests {
    private let start = ContinuousClock.now
    private let interval = Timing.terminalPillWidthInterval

    @Test func newPillsTakeTheirWidthAtOnceAndClosedOnesAreForgotten() {
        var throttle = TerminalPillWidthThrottle<Int>()
        throttle.update([1: 80, 2: 120], now: start)
        #expect(throttle.applied == [1: 80, 2: 120])
        #expect(throttle.nextDeadline == nil)
        throttle.update([2: 120, 3: 90], now: start + .milliseconds(10))
        #expect(throttle.applied == [2: 120, 3: 90])
    }

    @Test func aChangeAfterAQuietSpellIsAppliedAtOnce() {
        var throttle = TerminalPillWidthThrottle<Int>()
        throttle.update([1: 80], now: start)
        throttle.update([1: 140], now: start + .milliseconds(50))
        #expect(throttle.applied[1] == 140)
        throttle.update([1: 100], now: start + .milliseconds(50) + interval)
        #expect(throttle.applied[1] == 100)
    }

    /// live0110 LF.chat: Claude Code starts in a "zsh" tab: the sparkle replaces the dot (79 pt), then its title
    /// "✳ p1" needs 84 pt a moment later. The mark change starts no interval, so the title's width is not held back
    /// (the pill showed "✳…" for the whole interval); title churn after it is throttled again.
    @Test func aMarkChangeStartsNoInterval() {
        var throttle = TerminalPillWidthThrottle<Int>()
        throttle.update([1: 70], marks: [1: .running], now: start)
        throttle.update([1: 76], marks: [1: .running], now: start + .milliseconds(10)) // A title change: stamped.
        throttle.update([1: 79], marks: [1: .agent(.claude)], now: start + .milliseconds(20))
        #expect(throttle.applied[1] == 79, "the mark change is applied at once, inside the interval")
        throttle.update([1: 84], marks: [1: .agent(.claude)], now: start + .milliseconds(60))
        #expect(throttle.applied[1] == 84, "the title right after it too")
        #expect(throttle.nextDeadline == nil)
        throttle.update([1: 90], marks: [1: .agent(.claude)], now: start + .milliseconds(160))
        #expect(throttle.applied[1] == 84, "then the title churn is held again")
        #expect(throttle.nextDeadline == start + .milliseconds(60) + interval)
    }

    @Test func changesInsideTheIntervalFoldIntoOneAtItsEnd() {
        var throttle = TerminalPillWidthThrottle<Int>()
        throttle.update([1: 80], now: start)
        throttle.update([1: 140], now: start) // Applied: the first change.
        var changes = [throttle.applied[1]]
        // A spinner in the title: a new width every 100 ms.
        for step in 1 ... 14 {
            throttle.update([1: 140 + CGFloat(step % 3)], now: start + .milliseconds(100 * step))
            throttle.flush(now: start + .milliseconds(100 * step))
            if throttle.applied[1] != changes.last {
                changes.append(throttle.applied[1])
            }
        }
        #expect(changes == [140], "nothing re-flows inside the interval")
        #expect(throttle.nextDeadline == start + interval)
        throttle.flush(now: start + interval - .milliseconds(1))
        #expect(throttle.applied[1] == 140)
        throttle.flush(now: start + interval)
        #expect(throttle.applied[1] == 140 + CGFloat(14 % 3), "the last width, once the interval ends")
        #expect(throttle.nextDeadline == nil)
        // That was a change too: the next one waits a whole interval again.
        throttle.update([1: 90], now: start + interval + .milliseconds(10))
        #expect(throttle.applied[1] == 140 + CGFloat(14 % 3))
        #expect(throttle.nextDeadline == start + interval + interval)
    }

    @Test func aWidthThatReturnsBeforeTheIntervalEndsChangesNothing() {
        var throttle = TerminalPillWidthThrottle<Int>()
        throttle.update([1: 80], now: start)
        throttle.update([1: 90], now: start)
        throttle.update([1: 120], now: start + .milliseconds(100))
        throttle.update([1: 90], now: start + .milliseconds(200))
        #expect(throttle.nextDeadline == nil)
        throttle.flush(now: start + interval)
        #expect(throttle.applied[1] == 90)
    }

    @Test func eachPillHasItsOwnInterval() {
        var throttle = TerminalPillWidthThrottle<Int>()
        throttle.update([1: 80, 2: 80], now: start)
        throttle.update([1: 100, 2: 80], now: start)
        throttle.update([1: 110, 2: 100], now: start + .milliseconds(500))
        #expect(throttle.applied == [1: 100, 2: 100], "pill 2's first change is not held by pill 1's")
        #expect(throttle.nextDeadline == start + interval)
    }

    @Test func theIntervalIsANamedTiming() {
        #expect(TerminalPillWidthThrottle<Int>().interval == Timing.terminalPillWidthInterval)
        #expect(Timing.terminalPillWidthInterval >= .seconds(1))
    }
}
