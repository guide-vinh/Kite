import CoreServices
import Dispatch

/// Creates and starts the FSEventStream of one watch. Production uses `FSEventStreamFactory`; tests inject a starter
/// that blocks (as `FSEventStreamCreate` does while the kernel `open()` of the root and its parents waits) to show
/// that the caller of `FSEventsFileWatcher.events(for:debounce:)` is never blocked.
///
/// Always called on the watch session's own serial queue, never on the caller's thread (LC6, ADR 2026-11-26).
protocol EventStreamStarting: Sendable {
    /// Creates the stream on `path`, schedules it on `queue` and starts it; `nil` if creating or starting fails.
    func start(path: String, sink: RawEventSink, queue: DispatchQueue) -> FSEventStreamRef?
}
