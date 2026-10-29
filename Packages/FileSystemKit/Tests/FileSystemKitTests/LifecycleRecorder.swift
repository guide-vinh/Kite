@testable import FileSystemKit
import os

/// Records `WatcherLifecycleEvent`s from the watcher's synchronous hook.
final class LifecycleRecorder: Sendable {
    private let events = OSAllocatedUnfairLock<[WatcherLifecycleEvent]>(initialState: [])

    var recorded: [WatcherLifecycleEvent] {
        events.withLock { $0 }
    }

    func record(_ event: WatcherLifecycleEvent) {
        events.withLock { $0.append(event) }
    }
}
