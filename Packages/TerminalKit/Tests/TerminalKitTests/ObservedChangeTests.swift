import Foundation
import Observation
import Testing

/// `ObservedChange.wait(until:)`: woken by the observed change itself, with no deadline (brief T18, Fix round 4).
@MainActor
@Suite(.timeLimit(ObservedChange.hangGuard))
struct ObservedChangeTests {
    @Observable
    @MainActor
    final class Model {
        var value = 0
        var other = 0
    }

    /// Longer than one look of a polling wait, so the change below is queued behind real main-actor work.
    static let busyMainActor: Duration = .milliseconds(200)

    @Test func conditionThatHoldsReturnsAtOnce() async {
        let model = Model()
        model.value = 1
        #expect(await ObservedChange.wait { model.value == 1 })
    }

    /// The change comes from a main-actor job queued behind a synchronous block of main-actor work (what other tests
    /// do in a parallel run); the wait sees it whenever it runs, and other changes do not end the wait early.
    @Test func changeQueuedBehindABusyMainActorEndsTheWait() async {
        let model = Model()
        Task { @MainActor in
            Self.keepTheMainActorBusy(for: Self.busyMainActor)
            model.other = 1
            model.value = 1
            model.value = 2
        }
        #expect(await ObservedChange.wait { model.value == 2 })
        #expect(model.other == 1)
    }

    @Test func cancelledWaitReturnsFalse() async {
        let model = Model()
        let waiter = Task { @MainActor in
            await ObservedChange.wait { model.value == 1 }
        }
        waiter.cancel()
        #expect(await waiter.value == false)
    }

    /// Spins on the main actor without suspending, as a long synchronous test body does.
    private static func keepTheMainActorBusy(for duration: Duration) {
        let clock = ContinuousClock()
        let end = clock.now + duration
        while clock.now < end {}
    }
}
