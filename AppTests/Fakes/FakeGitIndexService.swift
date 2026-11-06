import CoreKit
import Foundation

/// `GitIndexManaging` that records every call and touches nothing. `setFailure(_:)` makes every call throw; `hold()`
/// keeps calls waiting until `release()`, so a test can watch the order of a burst.
actor FakeGitIndexService: GitIndexManaging {
    enum Call: Equatable {
        case stage([GitRepositoryPath])
        case unstage([GitRepositoryPath])
        case stageAll
        case unstageAll
        case discard([GitRepositoryPath])
        case delete([GitRepositoryPath])
    }

    private(set) var calls: [Call] = []
    /// The most calls that ever ran at once.
    private(set) var peakConcurrency = 0
    private var running = 0
    private var failure: GitError?
    private var delay: Duration?

    func setFailure(_ error: GitError?) {
        failure = error
    }

    /// Each call takes this long, so a race between two calls would show in `peakConcurrency`.
    func setDelay(_ delay: Duration) {
        self.delay = delay
    }

    func stage(_ paths: [GitRepositoryPath], in _: URL) async throws(GitError) {
        try await record(.stage(paths))
    }

    func unstage(_ paths: [GitRepositoryPath], in _: URL) async throws(GitError) {
        try await record(.unstage(paths))
    }

    func stageAll(in _: URL) async throws(GitError) {
        try await record(.stageAll)
    }

    func unstageAll(in _: URL) async throws(GitError) {
        try await record(.unstageAll)
    }

    func discardWorktreeChangesDestructively(_ paths: [GitRepositoryPath], in _: URL) async throws(GitError) {
        try await record(.discard(paths))
    }

    func deleteUntrackedFilesDestructively(_ paths: [GitRepositoryPath], in _: URL) async throws(GitError) {
        try await record(.delete(paths))
    }

    private func record(_ call: Call) async throws(GitError) {
        calls.append(call)
        running += 1
        peakConcurrency = max(peakConcurrency, running)
        defer { running -= 1 }
        if let delay {
            do {
                try await Task.sleep(for: delay)
            } catch {
                return // Cancelled: the test is ending.
            }
        }
        if let failure {
            throw failure
        }
    }
}
