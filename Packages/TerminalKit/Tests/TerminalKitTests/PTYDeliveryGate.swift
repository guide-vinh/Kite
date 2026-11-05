import Dispatch
import os

/// Blocks the first delivery of PTY output (on the reader thread) until `open()`; later deliveries pass straight
/// through. Lets a test hold the consumer to observe backpressure.
final class PTYDeliveryGate: Sendable {
    private enum Phase {
        case waitingForFirstDelivery
        case holding
        case open
    }

    private let semaphore = DispatchSemaphore(value: 0)
    private let phase = OSAllocatedUnfairLock(initialState: Phase.waitingForFirstDelivery)

    /// The first delivery is being held.
    var isHoldingDelivery: Bool {
        phase.withLock { $0 == .holding }
    }

    /// Runs on the reader thread before a chunk is recorded; blocks only the first one, until `open()`.
    func pass() {
        let hold = phase.withLock { phase in
            guard phase == .waitingForFirstDelivery else {
                return false
            }
            phase = .holding
            return true
        }
        if hold {
            semaphore.wait()
        }
    }

    /// Releases the held delivery (if any) and lets every later one through. Idempotent.
    func open() {
        let wasHolding = phase.withLock { phase in
            defer { phase = .open }
            return phase == .holding
        }
        if wasHolding {
            semaphore.signal()
        }
    }
}
