@testable import TerminalKit
import Testing

/// The pure resize coalescer (brief 50-peer-x2b A4): leading edge at once, one trailing send per interval with the
/// last grid, no re-send of an unchanged grid, nothing after `close()`.
struct TerminalResizeCoalescingTests {
    private static let interval: Duration = .milliseconds(80)
    private static let small = TerminalResizeGrid(columns: 80, rows: 24)
    private static let large = TerminalResizeGrid(columns: 120, rows: 40)
    private static let wide = TerminalResizeGrid(columns: 160, rows: 40)
    private let start = ContinuousClock.now

    private func at(_ milliseconds: Int) -> ContinuousClock.Instant {
        start + .milliseconds(milliseconds)
    }

    @Test func aLoneChangeIsSentAtOnce() {
        var coalescing = TerminalResizeCoalescing(interval: Self.interval)
        #expect(coalescing.submit(Self.large, now: at(0)) == .sendNow(Self.large))
        #expect(!coalescing.isTrailingScheduled)
    }

    @Test func aChangeAfterAQuietIntervalIsSentAtOnce() {
        var coalescing = TerminalResizeCoalescing(interval: Self.interval)
        _ = coalescing.submit(Self.small, now: at(0))
        #expect(coalescing.submit(Self.large, now: at(80)) == .sendNow(Self.large))
    }

    @Test func aChangeWithinTheIntervalWaitsForTheRestOfIt() {
        var coalescing = TerminalResizeCoalescing(interval: Self.interval)
        _ = coalescing.submit(Self.small, now: at(0))
        #expect(coalescing.submit(Self.large, now: at(30)) == .scheduleTrailing(
            after: .milliseconds(50),
            generation: 1
        ))
        #expect(coalescing.submit(Self.wide, now: at(40)) == .none)
        #expect(coalescing.trailingDidFire(generation: 1, now: at(80)) == Self.wide)
        #expect(coalescing.lastSent == Self.wide)
    }

    @Test func anEqualGridIsNotSentAgain() {
        var coalescing = TerminalResizeCoalescing(interval: Self.interval)
        _ = coalescing.submit(Self.large, now: at(0))
        #expect(coalescing.submit(Self.large, now: at(10)) == .none)
        #expect(coalescing.submit(Self.large, now: at(500)) == .none)
        #expect(!coalescing.isTrailingScheduled)
    }

    @Test func aBurstThatEndsWhereItBeganSendsNothingMore() {
        var coalescing = TerminalResizeCoalescing(interval: Self.interval)
        _ = coalescing.submit(Self.small, now: at(0))
        _ = coalescing.submit(Self.large, now: at(10))
        _ = coalescing.submit(Self.small, now: at(20))
        #expect(coalescing.trailingDidFire(generation: 1, now: at(80)) == nil)
    }

    @Test func aBurstOfThirtyChangesInThreeHundredMillisecondsGivesAtMostFiveSendsEndingWithTheLast() {
        var coalescing = TerminalResizeCoalescing(interval: Self.interval)
        var sends: [(at: Int, grid: TerminalResizeGrid)] = []
        var trailing: (deadline: Int, generation: Int)?
        let grids = (0 ..< 30).map { TerminalResizeGrid(columns: 80 + $0, rows: 24 + $0 % 3) }
        for time in stride(from: 0, through: 400, by: 10) {
            if let due = trailing, due.deadline <= time {
                trailing = nil
                if let grid = coalescing.trailingDidFire(generation: due.generation, now: at(due.deadline)) {
                    sends.append((due.deadline, grid))
                }
            }
            guard time / 10 < grids.count else {
                continue
            }
            switch coalescing.submit(grids[time / 10], now: at(time)) {
            case let .sendNow(grid): sends.append((time, grid))
            case let .scheduleTrailing(after: delay, generation: generation):
                trailing = (time + Int(delay / .milliseconds(1)), generation)
            case .none: break
            }
        }
        // N = ⌈300 ms / 80 ms⌉ + 1 (the leading send): 0, 80, 160, 240 and the trailing one at 320 with the last grid.
        #expect(sends.count <= 5)
        #expect(sends.last?.grid == grids.last)
        #expect(zip(sends, sends.dropFirst()).allSatisfy { $1.at - $0.at >= 80 })
    }

    @Test func closeDropsThePendingSendAndEveryLaterChange() {
        var coalescing = TerminalResizeCoalescing(interval: Self.interval)
        _ = coalescing.submit(Self.small, now: at(0))
        _ = coalescing.submit(Self.large, now: at(10))
        coalescing.close()
        #expect(coalescing.trailingDidFire(generation: 1, now: at(80)) == nil)
        #expect(coalescing.submit(Self.wide, now: at(500)) == .none)
    }

    @Test func theSpawnSizeIsNotSentAgainAndTheNextChangeGoesOutAtOnce() {
        var coalescing = TerminalResizeCoalescing(interval: Self.interval)
        coalescing.noteSent(Self.small)
        #expect(coalescing.submit(Self.small, now: at(0)) == .none)
        #expect(coalescing.submit(Self.large, now: at(1)) == .sendNow(Self.large))
    }

    @Test func aTimerMadeStaleByNoteSentSendsNothing() {
        var coalescing = TerminalResizeCoalescing(interval: Self.interval)
        _ = coalescing.submit(Self.small, now: at(0))
        _ = coalescing.submit(Self.large, now: at(10)) // Trailing generation 1.
        coalescing.noteSent(Self.wide)
        #expect(coalescing.submit(Self.small, now: at(20)) == .sendNow(Self.small))
        #expect(coalescing.submit(Self.large, now: at(30)) == .scheduleTrailing(
            after: .milliseconds(70),
            generation: 3
        ))
        #expect(coalescing.trailingDidFire(generation: 1, now: at(80)) == nil)
        #expect(coalescing.trailingDidFire(generation: 3, now: at(100)) == Self.large)
    }

    @Test func aZoomStepIsSentAtOnceAndReplacesThePendingSend() {
        var coalescing = TerminalResizeCoalescing(interval: Self.interval)
        _ = coalescing.submit(Self.small, now: at(0))
        _ = coalescing.submit(Self.large, now: at(10)) // Trailing generation 1.
        #expect(coalescing.sendNow(Self.wide, now: at(20)) == Self.wide)
        #expect(coalescing.trailingDidFire(generation: 1, now: at(80)) == nil)
        #expect(coalescing.sendNow(Self.wide, now: at(30)) == nil)
        #expect(coalescing.lastSent == Self.wide)
    }
}
