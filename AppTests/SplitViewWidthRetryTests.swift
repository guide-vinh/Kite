import AppKit
@testable import Kite
import Testing

/// `SplitViewWidthRetry` retries at the split view's width changes until the attempt is done (fix round M2-1).
@MainActor
struct SplitViewWidthRetryTests {
    private static let narrow = NSRect(x: 0, y: 0, width: 640, height: 420)
    private static let between = NSRect(x: 0, y: 0, width: 703, height: 420)
    private static let wide = NSRect(x: 0, y: 0, width: 800, height: 420)
    private static let taller = NSRect(x: 0, y: 0, width: 640, height: 500)

    @Test func retriesAtEachWidthChangeUntilDone() {
        let split = NSSplitView(frame: Self.narrow)
        let retry = SplitViewWidthRetry()
        var widths: [CGFloat] = []
        retry.retry(split, from: Self.narrow.width) {
            widths.append(split.frame.width)
            return split.frame.width >= Self.wide.width
        }
        #expect(widths.isEmpty)
        split.frame = Self.between
        split.frame = Self.wide
        split.frame = Self.narrow
        #expect(widths == [Self.between.width, Self.wide.width])
    }

    @Test func ignoresAFrameChangeThatKeepsTheWidth() {
        let split = NSSplitView(frame: Self.narrow)
        let retry = SplitViewWidthRetry()
        var runs = 0
        retry.retry(split, from: Self.narrow.width) {
            runs += 1
            return true
        }
        split.frame = Self.taller
        #expect(runs == 0)
        split.frame = Self.wide
        #expect(runs == 1)
    }

    @Test func runsAtOnceWhenTheWidthAlreadyChanged() {
        let split = NSSplitView(frame: Self.wide)
        let retry = SplitViewWidthRetry()
        var runs = 0
        retry.retry(split, from: Self.narrow.width) {
            runs += 1
            return true
        }
        #expect(runs == 1)
        split.frame = Self.narrow
        #expect(runs == 1)
    }

    @Test func cancelledOrReplacedRetryDoesNotRun() {
        let split = NSSplitView(frame: Self.narrow)
        let retry = SplitViewWidthRetry()
        var first = 0
        var second = 0
        retry.retry(split, from: Self.narrow.width) {
            first += 1
            return true
        }
        retry.retry(split, from: Self.narrow.width) {
            second += 1
            return true
        }
        split.frame = Self.wide
        #expect(first == 0)
        #expect(second == 1)
        retry.retry(split, from: Self.wide.width) {
            second += 1
            return true
        }
        retry.cancel()
        split.frame = Self.narrow
        #expect(second == 1)
    }
}
