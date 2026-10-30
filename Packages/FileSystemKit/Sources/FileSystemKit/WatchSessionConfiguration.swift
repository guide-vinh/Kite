import CoreKit
import os

/// Everything a `WatchSession` needs besides the stream and its queue.
struct WatchSessionConfiguration: Sendable {
    let coalescer: PathCoalescer
    let debounce: Duration
    /// The time source of the debounce.
    let clock: any DebounceClock
    /// Finished on stop so the raw-event pump ends.
    let rawContinuation: AsyncStream<[RawFileEvent]>.Continuation
    /// The consumer-facing stream.
    let output: AsyncStream<FileChangeEvent>.Continuation
    let logger: Logger
    let lifecycle: @Sendable (WatcherLifecycleEvent) -> Void
}
