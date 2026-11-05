import CoreKit
import Foundation

/// `GitService` with one preset result per folder (`.notARepository` for any other). Records every call.
actor FakePerFolderGitService: GitService {
    private(set) var calls: [URL] = []
    private let results: [URL: Result<GitRepositoryStatus, GitError>]

    init(results: [URL: Result<GitRepositoryStatus, GitError>]) {
        self.results = results
    }

    func status(at folder: URL) async throws(GitError) -> GitRepositoryStatus {
        calls.append(folder)
        return try (results[folder] ?? .failure(.notARepository)).get()
    }
}
