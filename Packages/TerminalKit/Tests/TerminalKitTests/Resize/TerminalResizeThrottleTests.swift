@testable import TerminalKit
import Testing

/// `TerminalResizeThrottle` on a fake clock: what reaches `send` for a lone change, a burst and a close.
@MainActor
struct TerminalResizeThrottleTests {
    private static let interval: Duration = .milliseconds(80)
    private static let frameInterval: Duration = .milliseconds(10)
    private static let burstLength = 30

    private final class Sent {
        var grids: [TerminalResizeGrid] = []
        var times: [Duration] = []
    }

    private func makeThrottle(_ clock: ManualResizeClock, into sent: Sent) -> TerminalResizeThrottle {
        let throttle = TerminalResizeThrottle(interval: Self.interval, now: { clock.now }, schedule: clock.scheduler)
        throttle.send = { grid in
            sent.grids.append(grid)
            sent.times.append(clock.elapsed)
        }
        return throttle
    }

    @Test func aLoneChangeIsSentAtOnce() {
        let clock = ManualResizeClock()
        let sent = Sent()
        let throttle = makeThrottle(clock, into: sent)
        throttle.submit(TerminalResizeGrid(columns: 100, rows: 30))
        #expect(sent.grids == [TerminalResizeGrid(columns: 100, rows: 30)])
        #expect(!throttle.hasPendingSend)
    }

    @Test func aBurstOfThirtyFramesGivesAtMostFiveSendsAndTheFinalGrid() {
        let clock = ManualResizeClock()
        let sent = Sent()
        let throttle = makeThrottle(clock, into: sent)
        let grids = (0 ..< Self.burstLength).map { TerminalResizeGrid(columns: 60 + 2 * $0, rows: 20 + $0 / 4) }
        for grid in grids {
            throttle.submit(grid)
            clock.advance(by: Self.frameInterval)
        }
        clock.advance(by: Self.interval)
        // N = ⌈300 ms / 80 ms⌉ + 1.
        #expect(sent.grids.count <= 5)
        #expect(sent.grids.first == grids.first)
        #expect(sent.grids.last == grids.last)
        #expect(zip(sent.times, sent.times.dropFirst()).allSatisfy { $1 - $0 >= Self.interval })
        #expect(!throttle.hasPendingSend)
    }

    @Test func equalGridsAreNotSentAgain() {
        let clock = ManualResizeClock()
        let sent = Sent()
        let throttle = makeThrottle(clock, into: sent)
        let grid = TerminalResizeGrid(columns: 100, rows: 30)
        throttle.submit(grid)
        clock.advance(by: Self.frameInterval)
        throttle.submit(grid)
        clock.advance(by: Self.interval * 2)
        throttle.submit(grid)
        #expect(sent.grids == [grid])
    }

    @Test func closeCancelsThePendingSend() {
        let clock = ManualResizeClock()
        let sent = Sent()
        let throttle = makeThrottle(clock, into: sent)
        throttle.submit(TerminalResizeGrid(columns: 100, rows: 30))
        clock.advance(by: Self.frameInterval)
        throttle.submit(TerminalResizeGrid(columns: 110, rows: 30))
        #expect(throttle.hasPendingSend)
        throttle.close()
        clock.advance(by: Self.interval * 2)
        throttle.submit(TerminalResizeGrid(columns: 120, rows: 30))
        #expect(sent.grids == [TerminalResizeGrid(columns: 100, rows: 30)])
    }
}
