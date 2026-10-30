import CoreKit
import CoreServices
import Foundation
import os

/// Owns one running FSEventStream and its debounce state.
///
/// The actor's executor is the same serial queue the stream is scheduled on, so `stop()` never runs
/// concurrently with an FSEvents callback, and no callback runs after the stream is invalidated.
actor WatchSession {
    private let queue: DispatchSerialQueue
    private let coalescer: PathCoalescer
    private let debounce: Duration
    private let clock: any DebounceClock
    private let rawContinuation: AsyncStream<[RawFileEvent]>.Continuation
    private let output: AsyncStream<FileChangeEvent>.Continuation
    private let logger: Logger
    private let lifecycle: @Sendable (WatcherLifecycleEvent) -> Void

    private var stream: FSEventStreamRef?
    private var pending: [RawFileEvent] = []
    private var firstPendingTime: ContinuousClock.Instant?
    private var flushTask: Task<Void, Never>?

    nonisolated var unownedExecutor: UnownedSerialExecutor {
        queue.asUnownedSerialExecutor()
    }

    init(
        stream: sending FSEventStreamRef,
        queue: DispatchSerialQueue,
        configuration: WatchSessionConfiguration
    ) {
        self.stream = stream
        self.queue = queue
        coalescer = configuration.coalescer
        debounce = configuration.debounce
        clock = configuration.clock
        rawContinuation = configuration.rawContinuation
        output = configuration.output
        logger = configuration.logger
        lifecycle = configuration.lifecycle
    }

    deinit {
        lifecycle(.deallocated)
    }

    /// Adds raw events and (re)schedules the flush: `debounce` after the last batch, but no later than
    /// `FileSystemTiming.maxCoalescingDelay` after the first pending batch, both measured on `clock`.
    func receive(_ batch: [RawFileEvent]) {
        guard stream != nil, !batch.isEmpty else { return }
        pending.append(contentsOf: batch)
        let now = clock.now
        let first = firstPendingTime ?? now
        firstPendingTime = first
        let deadline = min(now + debounce, first + FileSystemTiming.maxCoalescingDelay)
        flushTask?.cancel()
        flushTask = Task { [clock] in
            do {
                try await clock.sleep(until: deadline)
            } catch {
                // Cancelled: a newer batch rescheduled the flush, or the session stopped.
                return
            }
            guard !Task.isCancelled else { return }
            self.flush()
        }
    }

    /// Stops, invalidates and releases the stream (which releases the sink), and finishes both streams.
    func stop() {
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        self.stream = nil
        flushTask?.cancel()
        flushTask = nil
        pending = []
        rawContinuation.finish()
        output.finish()
        let rootPath = coalescer.resolvedRootPath
        logger.debug("Stopped watching \(rootPath, privacy: .private)")
        lifecycle(.stopped)
    }

    private func flush() {
        let batch = pending
        pending = []
        firstPendingTime = nil
        flushTask = nil
        guard stream != nil, let event = coalescer.coalesce(batch) else { return }
        output.yield(event)
    }
}
