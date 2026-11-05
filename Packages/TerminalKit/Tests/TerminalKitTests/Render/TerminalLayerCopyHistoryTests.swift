import Foundation
@testable import TerminalKit
import Testing

/// `TerminalLayerCopyHistory` (brief T17-mem): which rows a surface lacks compared with the shown one.
struct TerminalLayerCopyHistoryTests {
    @Test func generationsCountUpdates() {
        var history = TerminalLayerCopyHistory(capacity: 3)
        #expect(history.generation == 0)
        #expect(history.record(IndexSet([1])) == 1)
        #expect(history.record(nil) == 2)
        #expect(history.generation == 2)
    }

    @Test func rowsChangedIsTheUnionOfTheUpdatesInBetween() {
        var history = TerminalLayerCopyHistory(capacity: 3)
        let first = history.record(nil)
        let second = history.record(IndexSet([1, 2]))
        let third = history.record(IndexSet([5]))
        #expect(history.rowsChanged(since: first, upTo: third) == IndexSet([1, 2, 5]))
        #expect(history.rowsChanged(since: second, upTo: third) == IndexSet([5]))
        #expect(history.rowsChanged(since: third, upTo: third) == IndexSet(), "the same pixels: nothing to copy")
    }

    @Test func aShiftOrFullDrawInBetweenMeansCopyEverything() {
        var history = TerminalLayerCopyHistory(capacity: 3)
        let first = history.record(IndexSet([0]))
        history.record(nil)
        let third = history.record(IndexSet([3]))
        #expect(history.rowsChanged(since: first, upTo: third) == nil)
    }

    @Test func unknownNewerOrForgottenGenerationsMeanCopyEverything() {
        var history = TerminalLayerCopyHistory(capacity: 2)
        let first = history.record(IndexSet([0]))
        let second = history.record(IndexSet([1]))
        let third = history.record(IndexSet([2]))
        #expect(history.rowsChanged(since: nil, upTo: third) == nil, "a blank surface")
        #expect(history.rowsChanged(since: second, upTo: nil) == nil)
        #expect(history.rowsChanged(since: third, upTo: second) == nil, "held is newer")
        #expect(history.rowsChanged(since: first - 1, upTo: third) == nil, "older than the history")
        #expect(history.rowsChanged(since: first, upTo: third) == IndexSet([1, 2]))
    }
}
