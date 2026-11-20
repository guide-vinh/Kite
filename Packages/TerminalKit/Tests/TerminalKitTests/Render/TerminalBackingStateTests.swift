import Foundation
@testable import TerminalKit
import Testing

/// The backing store's bookkeeping (brief T17 round B2): marks accumulate, a shift moves them, a shift of the whole
/// height or a full mark draws everything.
struct TerminalBackingStateTests {
    /// A state with its first full draw taken.
    private static func clean() -> TerminalBackingState {
        var state = TerminalBackingState()
        _ = state.take()
        return state
    }

    @Test func aNewStateDrawsEverythingOnce() {
        var state = TerminalBackingState()
        #expect(state.take().full)
        #expect(state.isClean)
        #expect(state.take() == (false, 0, IndexSet()))
    }

    @Test func marksAccumulateUntilTaken() {
        var state = Self.clean()
        state.mark([2])
        state.mark([5, 6])
        #expect(state.take() == (false, 0, IndexSet([2, 5, 6])))
    }

    @Test func aShiftMovesEarlierMarksUpAndDropsThosePushedOff() {
        var state = Self.clean()
        state.mark([0, 1, 4])
        state.shift(by: 1, rowCount: 10)
        state.mark([9])
        state.shift(by: 2, rowCount: 10)
        #expect(state.take() == (false, 3, IndexSet([1, 7])))
    }

    @Test func shiftsAddingUpToTheHeightDrawEverything() {
        var state = Self.clean()
        state.shift(by: 6, rowCount: 10)
        state.shift(by: 4, rowCount: 10)
        let work = state.take()
        #expect(work.full)
        #expect(work.shift == 0)
    }

    /// A shift down (the scrollback viewport toward older lines, brief KX-07) moves marks down and drops those pushed
    /// off the bottom; shifts either way add up.
    @Test func aShiftDownMovesEarlierMarksDownAndDropsThosePushedOff() {
        var state = Self.clean()
        state.mark([0, 5, 9])
        state.shift(by: -2, rowCount: 10)
        state.mark([0])
        state.shift(by: 1, rowCount: 10)
        #expect(state.take() == (false, -1, IndexSet([1, 6])))
    }

    @Test func shiftsDownAddingUpToTheHeightDrawEverything() {
        var state = Self.clean()
        state.shift(by: -6, rowCount: 10)
        state.shift(by: -4, rowCount: 10)
        #expect(state.take().full)
    }

    @Test func aFullMarkSwallowsShiftsAndRows() {
        var state = Self.clean()
        state.shift(by: 2, rowCount: 10)
        state.markAll()
        state.mark([3])
        state.shift(by: 1, rowCount: 10)
        #expect(state.take() == (true, 0, IndexSet()))
    }
}
