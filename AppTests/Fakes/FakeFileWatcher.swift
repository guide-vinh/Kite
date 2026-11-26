import CoreKit
import Foundation
import os

/// `FileWatcher` whose stream the test feeds with `send(_:)`. Can be set to fail on start (and to start again later,
/// `setFailure(nil)`: the banner's Retry), or to end every stream at
/// once (`finishesAtOnce`: `WorkspaceViewModel.start()` then returns once the workspace has loaded, and the test
/// applies events itself with `handle(_:)`). `send(_:)` feeds the latest stream, `send(_:to:)` the latest stream of one
/// root (several workspaces sharing the fake).
final class FakeFileWatcher: FileWatcher {
    private let continuation = OSAllocatedUnfairLock<AsyncStream<FileChangeEvent>.Continuation?>(initialState: nil)
    private let continuations = OSAllocatedUnfairLock<[URL: AsyncStream<FileChangeEvent>.Continuation]>(
        initialState: [:]
    )
    private let watchedRoots = OSAllocatedUnfairLock<[URL]>(initialState: [])
    private let terminations = OSAllocatedUnfairLock<Int>(initialState: 0)
    private let failure: OSAllocatedUnfairLock<FileSystemError?>
    private let attempts = OSAllocatedUnfairLock<Int>(initialState: 0)
    private let finishesAtOnce: Bool
    private let startGate: WatchStartGate?

    /// - Parameter startGate: blocks every start's thread until it is released (LC6: a start that waits on the kernel).
    init(failure: FileSystemError? = nil, finishesAtOnce: Bool = false, startGate: WatchStartGate? = nil) {
        self.failure = OSAllocatedUnfairLock(initialState: failure)
        self.finishesAtOnce = finishesAtOnce
        self.startGate = startGate
    }

    /// The next starts fail with `failure` (`nil`: they succeed).
    func setFailure(_ failure: FileSystemError?) {
        self.failure.withLock { $0 = failure }
    }

    /// How many times a watch was asked for, failed or not.
    var startAttempts: Int {
        attempts.withLock { $0 }
    }

    var roots: [URL] {
        watchedRoots.withLock { $0 }
    }

    /// How many returned streams have terminated (the consumer was cancelled, or `finish()`).
    var terminatedCount: Int {
        terminations.withLock { $0 }
    }

    func events(for root: URL, debounce _: Duration) async throws(FileSystemError) -> AsyncStream<FileChangeEvent> {
        attempts.withLock { $0 += 1 }
        startGate?.block()
        if let failure = failure.withLock({ $0 }) {
            throw failure
        }
        watchedRoots.withLock { $0.append(root) }
        let (stream, continuation) = AsyncStream.makeStream(of: FileChangeEvent.self)
        continuation.onTermination = { [terminations] _ in
            terminations.withLock { $0 += 1 }
        }
        self.continuation.withLock { $0 = continuation }
        continuations.withLock { $0[root] = continuation }
        if finishesAtOnce {
            continuation.finish()
        }
        return stream
    }

    func send(_ event: FileChangeEvent) {
        _ = continuation.withLock { $0?.yield(event) }
    }

    func send(_ event: FileChangeEvent, to root: URL) {
        _ = continuations.withLock { $0[root]?.yield(event) }
    }

    func finish() {
        continuation.withLock { $0?.finish() }
    }
}
