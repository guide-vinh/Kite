@testable import Kite
import Testing

/// `RepeatingTick` (G3-B item 0): it ticks while running, stops on `stop()`, and a released tick ends its loop, so the
/// action is never called after its owner is gone.
@MainActor
struct RepeatingTickTests {
    private static let interval: Duration = .milliseconds(20)
    /// Several intervals: long enough for a live loop to tick more than once.
    private static let wait: Duration = .milliseconds(200)

    private final class Counter {
        var value = 0
    }

    @Test func runsUntilStopped() async throws {
        let counter = Counter()
        let tick = RepeatingTick(interval: Self.interval)
        tick.start { counter.value += 1 }
        #expect(tick.isRunning)
        #expect(await Poll.until { counter.value >= 2 })
        tick.stop()
        #expect(!tick.isRunning)
        let stopped = counter.value
        try await Task.sleep(for: Self.wait)
        #expect(counter.value == stopped)
    }

    @Test func releasedTickEndsItsLoop() async throws {
        let counter = Counter()
        var tick: RepeatingTick? = RepeatingTick(interval: Self.interval)
        tick?.start { counter.value += 1 }
        #expect(tick?.isRunning == true)
        tick = nil
        try await Task.sleep(for: Self.wait)
        #expect(counter.value == 0, "a released tick must not call its action")
    }

    @Test func releasedHolderCancelsItsTask() {
        let holder = RepeatingTickTaskHolder()
        let task = Task<Void, Never> {
            try? await Task.sleep(for: .seconds(3600)) // Cancelled by the holder; the error is the cancellation.
        }
        holder.replace(with: task)
        #expect(holder.isSet)
        holder.replace(with: nil)
        #expect(task.isCancelled)
        #expect(!holder.isSet)
    }
}
