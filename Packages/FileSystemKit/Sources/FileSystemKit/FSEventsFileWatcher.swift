import CoreKit
import Dispatch
import Foundation
import os

/// Watches a directory tree with FSEvents (file-level events) and emits debounced, coalesced changes.
///
/// Everything that touches the file system (checking the root, `FSEventStreamCreate`, starting the stream) runs on the
/// watch's own serial queue, never on the caller's thread: `FSEventStreamCreate` opens the root and every parent, and
/// that `open()` can block for seconds (LC6: a project opened under a privacy-protected folder hung the main thread).
public struct FSEventsFileWatcher: FileWatcher {
    private static let queueLabelSuffix = "watcher"

    private let loggerFactory: LoggerFactory
    private let lifecycle: @Sendable (WatcherLifecycleEvent) -> Void
    private let clock: any DebounceClock
    private let starter: any EventStreamStarting

    public init(loggerFactory: LoggerFactory) {
        self.init(loggerFactory: loggerFactory, lifecycle: { _ in })
    }

    /// - Parameters:
    ///   - clock: the debounce's time source (real time unless a test injects its own).
    ///   - starter: creates and starts the FSEventStream on the watch's queue (a test injects one that blocks).
    ///   - lifecycle: called on start, stop and session deallocation (observed by tests).
    init(
        loggerFactory: LoggerFactory,
        clock: any DebounceClock = ContinuousDebounceClock(),
        starter: any EventStreamStarting = FSEventStreamFactory(),
        lifecycle: @escaping @Sendable (WatcherLifecycleEvent) -> Void
    ) {
        self.loggerFactory = loggerFactory
        self.clock = clock
        self.starter = starter
        self.lifecycle = lifecycle
    }

    /// Suspends (never blocks) the caller while the watch's queue checks `root` and creates and starts the stream.
    public func events(
        for root: URL,
        debounce: Duration
    ) async throws(FileSystemError) -> AsyncStream<FileChangeEvent> {
        let queue = DispatchSerialQueue(label: queueLabel)
        let started: Result<AsyncStream<FileChangeEvent>, FileSystemError> = await withCheckedContinuation { result in
            queue.async {
                result.resume(returning: startOnQueue(root: root, debounce: debounce, queue: queue))
            }
        }
        return try started.get()
    }

    /// The whole start, on `queue` (the session's executor and the stream's dispatch queue).
    private func startOnQueue(
        root: URL,
        debounce: Duration,
        queue: DispatchSerialQueue
    ) -> Result<AsyncStream<FileChangeEvent>, FileSystemError> {
        dispatchPrecondition(condition: .onQueue(queue))
        let logger = loggerFactory.logger(for: .fileSystemKit)
        let rootPath = root.path(percentEncoded: false)
        do throws(FileSystemError) {
            try validate(root, logger: logger)
        } catch {
            return .failure(error)
        }
        let coalescer = PathCoalescer(root: root)
        let (rawEvents, rawContinuation) = AsyncStream.makeStream(of: [RawFileEvent].self)
        guard let stream = starter.start(
            path: coalescer.resolvedRootPath,
            sink: RawEventSink(continuation: rawContinuation),
            queue: queue
        ) else {
            rawContinuation.finish()
            logger.error("FSEventStream could not be created or started for \(rootPath, privacy: .private)")
            return .failure(.watchFailed(root))
        }
        let (output, outputContinuation) = AsyncStream.makeStream(of: FileChangeEvent.self)
        let configuration = WatchSessionConfiguration(
            coalescer: coalescer,
            debounce: debounce,
            clock: clock,
            rawContinuation: rawContinuation,
            output: outputContinuation,
            logger: logger,
            lifecycle: lifecycle
        )
        let session = WatchSession(stream: stream, queue: queue, configuration: configuration)
        connect(session, rawEvents: rawEvents, output: outputContinuation)
        logger.debug("Started watching \(rootPath, privacy: .private)")
        lifecycle(.started)
        return .success(output)
    }

    private func validate(_ root: URL, logger: Logger) throws(FileSystemError) {
        do throws(FileSystemError) {
            try DirectoryValidator.validate(root)
        } catch {
            let rootPath = root.path(percentEncoded: false)
            logger.error("Cannot watch \(rootPath, privacy: .private): \(String(describing: error), privacy: .private)")
            throw error
        }
    }

    /// Pumps raw batches into the session, and stops the session when the consumer cancels or drops
    /// the output stream. Both closures hold the session only until the stream ends.
    private func connect(
        _ session: WatchSession,
        rawEvents: AsyncStream<[RawFileEvent]>,
        output: AsyncStream<FileChangeEvent>.Continuation
    ) {
        Task {
            for await batch in rawEvents {
                await session.receive(batch)
            }
        }
        output.onTermination = { _ in
            Task { await session.stop() }
        }
    }

    private var queueLabel: String {
        [loggerFactory.subsystem, LogCategory.fileSystemKit.name, Self.queueLabelSuffix].joined(separator: ".")
    }
}
