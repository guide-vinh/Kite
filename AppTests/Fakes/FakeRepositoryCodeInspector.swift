import CoreKit
import Foundation
import os

/// `RepositoryCodeInspecting` that answers a scripted report (or error) and counts its calls.
final class FakeRepositoryCodeInspector: RepositoryCodeInspecting {
    private let state: OSAllocatedUnfairLock<(result: Result<RepositoryCodeReport, GitError>, calls: Int)>

    init(_ result: Result<RepositoryCodeReport, GitError>) {
        state = OSAllocatedUnfairLock(initialState: (result, 0))
    }

    var calls: Int {
        state.withLock { $0.calls }
    }

    func set(_ result: Result<RepositoryCodeReport, GitError>) {
        state.withLock { $0.result = result }
    }

    func repositoryCode(in _: URL) async throws(GitError) -> RepositoryCodeReport {
        let result = state.withLock { state in
            state.calls += 1
            return state.result
        }
        return try result.get()
    }
}
