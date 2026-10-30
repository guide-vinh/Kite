import CoreKit
import Foundation
import os

/// `FileWatcher` whose stream the test feeds with `send(_:)`. Can be set to fail on start, or to end every stream at
/// once (`finishesAtOnce`: `WorkspaceViewModel.start()` then returns once the workspace has loaded, and the test
/// applies events itself with `handle(_:)`).
final class FakeFileWatcher: FileWatcher {
    private let continuation = OSAllocatedUnfairLock<AsyncStream<FileChangeEvent>.Continuation?>(initialState: nil)
    private let watchedRoots = OSAllocatedUnfairLock<[URL]>(initialState: [])
    private let terminations = OSAllocatedUnfairLock<Int>(initialState: 0)
    private let failure: FileSystemError?
    private let finishesAtOnce: Bool

    init(failure: FileSystemError? = nil, finishesAtOnce: Bool = false) {
        self.failure = failure
        self.finishesAtOnce = finishesAtOnce
    }

    var roots: [URL] {
        watchedRoots.withLock { $0 }
    }

    /// How many returned streams have terminated (the consumer was cancelled, or `finish()`).
    var terminatedCount: Int {
        terminations.withLock { $0 }
    }

    func events(for root: URL, debounce _: Duration) throws(FileSystemError) -> AsyncStream<FileChangeEvent> {
        if let failure {
            throw failure
        }
        watchedRoots.withLock { $0.append(root) }
        let (stream, continuation) = AsyncStream.makeStream(of: FileChangeEvent.self)
        continuation.onTermination = { [terminations] _ in
            terminations.withLock { $0 += 1 }
        }
        self.continuation.withLock { $0 = continuation }
        if finishesAtOnce {
            continuation.finish()
        }
        return stream
    }

    func send(_ event: FileChangeEvent) {
        _ = continuation.withLock { $0?.yield(event) }
    }

    func finish() {
        continuation.withLock { $0?.finish() }
    }
}
