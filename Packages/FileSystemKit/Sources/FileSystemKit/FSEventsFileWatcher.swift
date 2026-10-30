import CoreKit
import Dispatch
import Foundation
import os

/// Watches a directory tree with FSEvents (file-level events) and emits debounced, coalesced changes.
public struct FSEventsFileWatcher: FileWatcher {
    private static let queueLabelSuffix = "watcher"

    private let loggerFactory: LoggerFactory
    private let lifecycle: @Sendable (WatcherLifecycleEvent) -> Void
    private let clock: any DebounceClock

    public init(loggerFactory: LoggerFactory) {
        self.init(loggerFactory: loggerFactory, lifecycle: { _ in })
    }

    /// - Parameters:
    ///   - lifecycle: called on start, stop and session deallocation (observed by tests).
    ///   - clock: the debounce's time source (real time unless a test injects its own).
    init(
        loggerFactory: LoggerFactory,
        clock: any DebounceClock = ContinuousDebounceClock(),
        lifecycle: @escaping @Sendable (WatcherLifecycleEvent) -> Void
    ) {
        self.loggerFactory = loggerFactory
        self.clock = clock
        self.lifecycle = lifecycle
    }

    public func events(for root: URL, debounce: Duration) throws(FileSystemError) -> AsyncStream<FileChangeEvent> {
        let logger = loggerFactory.logger(for: .fileSystemKit)
        let rootPath = root.path(percentEncoded: false)
        try validate(root, logger: logger)
        let coalescer = PathCoalescer(root: root)
        let (rawEvents, rawContinuation) = AsyncStream.makeStream(of: [RawFileEvent].self)
        let queue = DispatchSerialQueue(label: queueLabel)
        guard let stream = FSEventStreamFactory.start(
            path: coalescer.resolvedRootPath,
            sink: RawEventSink(continuation: rawContinuation),
            queue: queue
        ) else {
            rawContinuation.finish()
            logger.error("FSEventStream could not be created or started for \(rootPath, privacy: .private)")
            throw .watchFailed(root)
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
        return output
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
