import CoreKit
import Foundation
import os

/// `FolderWatcher` that records the sets it is given and reports the changes the test sends.
final class FakeFolderWatcher: FolderWatcher {
    private struct State {
        var sets: [[String]] = []
        var changes: AsyncStream<Set<URL>>.Continuation?
        var isEnded = false
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    /// The paths of the latest set, in the order given.
    var watched: [String] {
        state.withLock { $0.sets.last ?? [] }
    }

    /// Whether the consumer stopped the watch.
    var isEnded: Bool {
        state.withLock { $0.isEnded }
    }

    func send(_ folders: Set<URL>) {
        _ = state.withLock { $0.changes?.yield(folders) }
    }

    func changes(in folders: AsyncStream<[URL]>) -> AsyncStream<Set<URL>> {
        let (changes, continuation) = AsyncStream.makeStream(of: Set<URL>.self)
        state.withLock { $0.changes = continuation }
        let reading = Task { [state] in
            for await set in folders {
                let paths = set.map(FakeDirectoryLister.path)
                state.withLock { $0.sets.append(paths) }
            }
        }
        continuation.onTermination = { [state] _ in
            reading.cancel()
            state.withLock { $0.isEnded = true }
        }
        return changes
    }
}
