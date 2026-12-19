@testable import Kite
import Testing

/// `RepeatingTick` (G3-B item 0, FLAKES0118 A1): it ticks while running, stops on `stop()`, and a released tick ends
/// its loop, so the action is never called after its owner is gone. The sleep is scripted, so no test races a wall
/// clock.
@MainActor
struct RepeatingTickTests {
    /// Never waited for: the scripted sleep decides when an interval has passed.
    private static let interval: Duration = .seconds(3600)

    private final class Counter {
        var value = 0
    }

    @Test func runsUntilStopped() async {
        let sleep = ScriptedSleep()
        let counter = Counter()
        let tick = RepeatingTick(interval: Self.interval, sleep: sleep.sleep)
        let loop = tick.start { counter.value += 1 }
        #expect(tick.isRunning)
        for ticks in 1 ... 2 {
            await sleep.waitForCalls(ticks)
            sleep.release()
        }
        await sleep.waitForCalls(3)
        #expect(counter.value == 2)
        tick.stop()
        #expect(!tick.isRunning)
        await loop.value
        #expect(counter.value == 2, "a stopped tick must not call its action again")
    }

    /// The interval has passed (the sleep returned) but the loop has not run yet when `stop()` comes: the action must
    /// not run. The test keeps the main actor from the release until `stop()`, so the loop resumes only after it.
    @Test func stopAfterTheSleepReturnedSkipsTheTick() async {
        let sleep = ScriptedSleep()
        let counter = Counter()
        let tick = RepeatingTick(interval: Self.interval, sleep: sleep.sleep)
        let loop = tick.start { counter.value += 1 }
        await sleep.waitForCalls(1)
        sleep.release()
        tick.stop()
        await loop.value
        #expect(counter.value == 0, "a tick stopped after its sleep returned must not call its action")
    }

    @Test func releasedTickEndsItsLoop() async {
        let sleep = ScriptedSleep()
        let counter = Counter()
        var tick: RepeatingTick? = RepeatingTick(interval: Self.interval, sleep: sleep.sleep)
        let loop = tick?.start { counter.value += 1 }
        #expect(tick?.isRunning == true)
        await sleep.waitForCalls(1)
        tick = nil
        await loop?.value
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
