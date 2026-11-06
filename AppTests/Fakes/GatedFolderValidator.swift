import Foundation
@testable import Kite
import os

/// `FolderValidating` where one path's check never returns until `release()`, like an unmounted drive; every other path
/// answers at once from `directories`.
final class GatedFolderValidator: FolderValidating {
    private struct State {
        var isReleased = false
        var waiting: [CheckedContinuation<Void, Never>] = []
    }

    private let directories: Set<URL>
    private let slowPath: URL
    private let state = OSAllocatedUnfairLock(initialState: State())

    init(directories: Set<URL>, slowPath: URL) {
        self.directories = directories
        self.slowPath = slowPath
    }

    func validateDirectory(_ url: URL) async throws(ProjectOpenError) -> URL {
        guard directories.contains(url) else {
            throw .notFound(path: url.path(percentEncoded: false))
        }
        return url
    }

    func isExistingDirectory(_ url: URL) async -> Bool {
        if url == slowPath {
            await withCheckedContinuation { continuation in
                let resumeNow = state.withLock { state in
                    if state.isReleased {
                        return true
                    }
                    state.waiting.append(continuation)
                    return false
                }
                if resumeNow {
                    continuation.resume()
                }
            }
        }
        return directories.contains(url)
    }

    func release() {
        let waiting = state.withLock { state in
            state.isReleased = true
            defer { state.waiting = [] }
            return state.waiting
        }
        waiting.forEach { $0.resume() }
    }
}
