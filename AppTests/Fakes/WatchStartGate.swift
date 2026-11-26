import Dispatch
import Foundation
import os

/// Holds `FakeFileWatcher`'s start back by blocking the calling thread (as the kernel `open()` in
/// `FSEventStreamCreate` did in LC6) until `unblock()` or `limit`, whichever comes first.
final class WatchStartGate: Sendable {
    static let defaultLimit: Duration = .seconds(2)
    private static let attosecondsPerSecond = 1e18

    private let release = DispatchSemaphore(value: 0)
    private let state = OSAllocatedUnfairLock(initialState: (entered: false, returned: false))
    private let limit: Duration

    init(limit: Duration = defaultLimit) {
        self.limit = limit
    }

    /// `true` while a start is held back.
    var isBlocked: Bool {
        state.withLock { $0.entered && !$0.returned }
    }

    func unblock() {
        release.signal()
    }

    /// Called by the fake on the thread that runs its start.
    func block() {
        state.withLock { $0.entered = true }
        let seconds = Double(limit.components.seconds) + Double(limit.components.attoseconds) / Self
            .attosecondsPerSecond
        _ = release.wait(timeout: .now() + seconds) // Released early or timed out: either way the start goes on.
        state.withLock { $0.returned = true }
    }
}
