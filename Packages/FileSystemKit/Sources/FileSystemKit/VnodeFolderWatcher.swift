import CoreKit
import Dispatch
import Foundation

/// `FolderWatcher` on kqueue vnode sources, one open descriptor per folder: the kernel reports a change within a
/// millisecond, where FSEvents can take more than a second (ADR 2026-12-26-open-folders-are-watched-directly).
///
/// All watches of one instance (one per open project) share the limit `FileSystemLimits.maxWatchedFolders`.
public struct VnodeFolderWatcher: FolderWatcher {
    private static let queueLabelSuffix = "folders"

    private let loggerFactory: LoggerFactory
    private let budget: FolderWatchBudget
    private let clock: any DebounceClock

    public init(loggerFactory: LoggerFactory) {
        self.init(loggerFactory: loggerFactory, limit: FileSystemLimits.maxWatchedFolders)
    }

    /// Tests pass a small limit, and a clock they move themselves.
    init(loggerFactory: LoggerFactory, limit: Int, clock: any DebounceClock = ContinuousDebounceClock()) {
        self.loggerFactory = loggerFactory
        budget = FolderWatchBudget(limit: limit)
        self.clock = clock
    }

    public func changes(in folders: AsyncStream<[URL]>) -> AsyncStream<Set<URL>> {
        let (changes, output) = AsyncStream.makeStream(of: Set<URL>.self)
        let session = FolderWatchSession(
            queue: DispatchSerialQueue(label: queueLabel), budget: budget, clock: clock, output: output,
            logger: loggerFactory.logger(for: .fileSystemKit)
        )
        let feeding = Task {
            for await set in folders {
                await session.update(set)
            }
            await session.stop()
        }
        output.onTermination = { _ in
            feeding.cancel() // Ends the loop above, which stops the session.
        }
        return changes
    }

    private var queueLabel: String {
        [loggerFactory.subsystem, LogCategory.fileSystemKit.name, Self.queueLabelSuffix].joined(separator: ".")
    }
}
