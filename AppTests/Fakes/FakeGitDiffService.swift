import CoreKit
import Foundation

/// `GitDiffProviding` returning a preset result and recording the requests.
actor FakeGitDiffService: GitDiffProviding {
    private(set) var requests: [GitDiffRequest] = []
    private var result: Result<GitDiffResult, GitError> = .success(.noChanges)

    func setResult(_ result: Result<GitDiffResult, GitError>) {
        self.result = result
    }

    func diff(_ request: GitDiffRequest, in _: URL) async throws(GitError) -> GitDiffResult {
        requests.append(request)
        return try result.get()
    }
}
