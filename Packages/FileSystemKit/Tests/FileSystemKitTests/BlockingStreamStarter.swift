import CoreServices
import Dispatch
@testable import FileSystemKit
import os

/// An `EventStreamStarting` that blocks its thread (as a kernel `open()` waiting on a privacy check does, LC6) until
/// `unblock()` or `TestTiming.blockedStreamStart`, then creates and starts the real stream.
final class BlockingStreamStarter: EventStreamStarting {
    private let release = DispatchSemaphore(value: 0)
    private let state = OSAllocatedUnfairLock(initialState: (entered: false, returned: false))
    private let blockFor: Duration

    init(blockFor: Duration = TestTiming.blockedStreamStart) {
        self.blockFor = blockFor
    }

    /// `true` while `start` is held back.
    var isBlocked: Bool {
        state.withLock { $0.entered && !$0.returned }
    }

    var hasReturned: Bool {
        state.withLock { $0.returned }
    }

    func unblock() {
        release.signal()
    }

    func start(path: String, sink: RawEventSink, queue: DispatchQueue) -> FSEventStreamRef? {
        state.withLock { $0.entered = true }
        _ = release.wait(timeout: .now() + blockFor.timeInterval) // Released early or timed out: both start.
        defer { state.withLock { $0.returned = true } }
        return FSEventStreamFactory().start(path: path, sink: sink, queue: queue)
    }
}
