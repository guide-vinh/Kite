@testable import Kite
import Testing

/// When a rail tile's hover hint shows (report R1): after the delay while hovered; gone at once on exit or press; not
/// again after a press until the pointer has left.
struct ProjectRailHintStateTests {
    @Test func showsOnlyAfterTheDelayWhileHovered() {
        var state = ProjectRailHintState()
        #expect(!state.wantsDelay)
        state.delayElapsed()
        #expect(!state.isShown, "no hover, no hint")
        state.hoverChanged(true)
        #expect(state.wantsDelay)
        #expect(!state.isShown, "not before the delay")
        state.delayElapsed()
        #expect(state.isShown)
        #expect(!state.wantsDelay)
    }

    @Test func exitHidesAtOnce() {
        var state = ProjectRailHintState()
        state.hoverChanged(true)
        state.delayElapsed()
        state.hoverChanged(false)
        #expect(!state.isShown)
        #expect(!state.wantsDelay)
        state.delayElapsed() // A stale delay after the exit.
        #expect(!state.isShown)
    }

    @Test func pressHidesAndSuppressesUntilExit() {
        var state = ProjectRailHintState()
        state.hoverChanged(true)
        state.delayElapsed()
        state.pressed()
        #expect(!state.isShown)
        #expect(!state.wantsDelay)
        state.delayElapsed()
        #expect(!state.isShown, "no hint again while the pointer stays")
        state.hoverChanged(true)
        state.delayElapsed()
        #expect(!state.isShown)
        state.hoverChanged(false)
        state.hoverChanged(true)
        #expect(state.wantsDelay, "leaving and coming back allows it again")
        state.delayElapsed()
        #expect(state.isShown)
    }

    @Test func pressBeforeTheDelayShowsNone() {
        var state = ProjectRailHintState()
        state.hoverChanged(true)
        state.pressed()
        state.delayElapsed()
        #expect(!state.isShown)
    }
}
