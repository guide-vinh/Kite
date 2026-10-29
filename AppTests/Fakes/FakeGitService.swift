import CoreKit
import Foundation

/// `GitService` returning a preset result. Records every call; `hold()` makes calls wait until `release()`.
actor FakeGitService: GitService {
    private(set) var calls: [URL] = []
    private var result: Result<GitRepositoryStatus, GitError>
    private var isHolding = false
    private var held: [CheckedContinuation<Void, Never>] = []

    init(result: Result<GitRepositoryStatus, GitError>) {
        self.result = result
    }

    var callCount: Int {
        calls.count
    }

    func setResult(_ result: Result<GitRepositoryStatus, GitError>) {
        self.result = result
    }

    /// Calls from now on wait until `release()`.
    func hold() {
        isHolding = true
    }

    /// Lets every waiting call finish; later calls no longer wait.
    func release() {
        isHolding = false
        let waiting = held
        held = []
        for continuation in waiting {
            continuation.resume()
        }
    }

    func status(at folder: URL) async throws(GitError) -> GitRepositoryStatus {
        calls.append(folder)
        if isHolding {
            await withCheckedContinuation { held.append($0) }
        }
        return try result.get()
    }
}
