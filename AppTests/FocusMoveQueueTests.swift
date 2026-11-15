@testable import Kite
import Observation
import Testing

/// UX1-18: a keyboard move asked for while a branch switch runs waits for git to end (a fake switch that ends later),
/// the last one asked wins, and it is dropped when the end leaves a card to read.
@MainActor
struct FocusMoveQueueTests {
    /// The fake switch: `isRunning` turns false when it ends; `leavesCard` is the refused card that stays.
    @MainActor
    @Observable
    final class FakeSwitch {
        var isRunning = false
        var leavesCard = false
    }

    @MainActor
    private final class Harness {
        let queue = FocusMoveQueue()
        let fakeSwitch = FakeSwitch()
        private(set) var ran: [String] = []

        init() {
            queue.isBlocked = { [fakeSwitch] in fakeSwitch.isRunning }
            queue.mayRun = { [fakeSwitch] in !fakeSwitch.leavesCard }
        }

        func move(_ name: String) -> @MainActor () -> Void {
            { [weak self] in self?.ran.append(name) }
        }
    }

    @Test func aMoveRunsAtOnceWhenNothingRuns() {
        let harness = Harness()
        #expect(harness.queue.perform(harness.move("files")))
        #expect(harness.ran == ["files"])
        #expect(!harness.queue.hasPendingMove)
    }

    @Test func aMoveWaitsForTheSwitchAndTheLastOneWins() async {
        let harness = Harness()
        harness.fakeSwitch.isRunning = true
        #expect(!harness.queue.perform(harness.move("terminal")))
        #expect(!harness.queue.perform(harness.move("files")))
        await Task.yield()
        #expect(harness.ran.isEmpty, "nothing runs while git runs")
        #expect(harness.queue.hasPendingMove)

        harness.fakeSwitch.isRunning = false
        #expect(await Poll.until { harness.ran == ["files"] }, "the last move runs once git ended")
        #expect(!harness.queue.hasPendingMove)
    }

    @Test func aChangeThatLeavesGitRunningKeepsTheMoveWaiting() async {
        let harness = Harness()
        harness.fakeSwitch.isRunning = true
        harness.queue.enqueue(harness.move("files"))
        harness.fakeSwitch.isRunning = true // A write the queue observes: the switch still runs.
        await Task.yield()
        await Task.yield()
        #expect(harness.ran.isEmpty)
        #expect(harness.queue.hasPendingMove)
        harness.fakeSwitch.isRunning = false
        #expect(await Poll.until { harness.ran == ["files"] })
    }

    @Test func aSwitchThatEndsOnACardDropsTheMove() async {
        let harness = Harness()
        harness.fakeSwitch.isRunning = true
        harness.queue.enqueue(harness.move("files"))
        harness.fakeSwitch.leavesCard = true
        harness.fakeSwitch.isRunning = false
        #expect(await Poll.until { !harness.queue.hasPendingMove })
        #expect(harness.ran.isEmpty, "dropped: the card must be read first")
        harness.fakeSwitch.leavesCard = false
        #expect(harness.queue.perform(harness.move("terminal")), "the next move runs as usual")
        #expect(harness.ran == ["terminal"])
    }
}
