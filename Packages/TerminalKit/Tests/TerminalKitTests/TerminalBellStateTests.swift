@testable import TerminalKit
import Testing

/// The bell's pure model (Q10, TE-SEC-06): time is passed in, nothing sleeps.
struct TerminalBellStateTests {
    private static let interval: Duration = .seconds(1)
    private static let start = ContinuousClock.now

    private func state() -> TerminalBellState {
        TerminalBellState(minimumInterval: Self.interval)
    }

    private func time(_ offset: Duration) -> ContinuousClock.Instant {
        Self.start + offset
    }

    @Test func manyBellsInsideTheIntervalGiveOneFlashAndChangeNothing() {
        var bell = state()
        bell.ring(visibility: .inView, reduceMotion: false, now: time(.zero))
        let afterFirst = bell
        for milliseconds in 1 ..< 1000 {
            bell.ring(visibility: .inView, reduceMotion: false, now: time(.milliseconds(milliseconds)))
        }
        #expect(bell == afterFirst)
        #expect(bell.flashGeneration == 1)
    }

    @Test func aBellAfterTheIntervalFlashesAgain() {
        var bell = state()
        bell.ring(visibility: .inView, reduceMotion: false, now: time(.zero))
        bell.ring(visibility: .inView, reduceMotion: false, now: time(Self.interval))
        #expect(bell.flashGeneration == 2)
    }

    /// A long stream flashes at most once per interval and leaves nothing to play when it stops.
    @Test func aStreamOfBellsIsBoundedAndNothingIsQueued() {
        var bell = state()
        let bells = 100_000
        for bellIndex in 0 ..< bells {
            bell.ring(visibility: .inView, reduceMotion: false, now: time(.microseconds(bellIndex * 100)))
        }
        // 100 000 bells at 100 µs = 10 s: one flash at each interval boundary and the first.
        #expect(bell.flashGeneration == 10)
        let afterStream = bell
        bell.ring(visibility: .inView, reduceMotion: false, now: time(.seconds(10)))
        #expect(afterStream.flashGeneration == 10)
        #expect(bell.flashGeneration == 11)
    }

    @Test func eachTabHasItsOwnState() {
        var noisy = state()
        var quiet = state()
        for milliseconds in 0 ..< 500 {
            noisy.ring(visibility: .inView, reduceMotion: false, now: time(.milliseconds(milliseconds)))
        }
        quiet.ring(visibility: .inView, reduceMotion: false, now: time(.milliseconds(1)))
        #expect(noisy.flashGeneration == 1)
        #expect(quiet.flashGeneration == 1)
    }

    @Test func aTabInViewFlashesAndGetsNoMark() {
        var bell = state()
        bell.ring(visibility: .inView, reduceMotion: false, now: time(.zero))
        #expect(bell.flashGeneration == 1)
        #expect(!bell.isMarked)
    }

    @Test func aTabNotInViewGetsTheMarkAndFlashesWhenTheStripIsOnScreen() {
        var bell = state()
        bell.ring(visibility: .stripVisible, reduceMotion: false, now: time(.zero))
        #expect(bell.isMarked)
        #expect(bell.flashGeneration == 1)
    }

    /// Nothing is on screen to flash, and the unseen bell uses no rate-limit slot.
    @Test func aHiddenStripGetsTheMarkWithoutAFlashAndKeepsTheSlot() {
        var bell = state()
        bell.ring(visibility: .hidden, reduceMotion: false, now: time(.zero))
        #expect(bell.isMarked)
        #expect(bell.flashGeneration == 0)
        bell.ring(visibility: .stripVisible, reduceMotion: false, now: time(.milliseconds(1)))
        #expect(bell.flashGeneration == 1)
    }

    @Test(arguments: [TerminalBellVisibility.inView, .stripVisible, .hidden])
    func reduceMotionGetsTheMarkWithoutAFlash(visibility: TerminalBellVisibility) {
        var bell = state()
        bell.ring(visibility: visibility, reduceMotion: true, now: time(.zero))
        #expect(bell.isMarked)
        #expect(bell.flashGeneration == 0)
    }

    @Test func clearingTheMarkKeepsTheRateLimit() {
        var bell = state()
        bell.ring(visibility: .stripVisible, reduceMotion: false, now: time(.zero))
        bell.clearMark()
        #expect(!bell.isMarked)
        bell.ring(visibility: .stripVisible, reduceMotion: false, now: time(.milliseconds(10)))
        #expect(bell.isMarked)
        #expect(bell.flashGeneration == 1)
    }
}
