import CoreKit
import Foundation

/// `GitDiffProviding` returning a preset result and recording the requests. With `hold(_:)` a read waits until it is
/// released or its task is cancelled, as a slow git does.
actor FakeGitDiffService: GitDiffProviding {
    private(set) var requests: [GitDiffRequest] = []
    private var result: Result<GitDiffResult, GitError> = .success(.noChanges)
    private var isHeld = false
    private var sizes = GitDiffSizes(old: nil, new: nil)
    /// How often a held read looks at the gate.
    private static let pollInterval: Duration = .milliseconds(2)

    func setResult(_ result: Result<GitDiffResult, GitError>) {
        self.result = result
    }

    func setSizes(_ sizes: GitDiffSizes) {
        self.sizes = sizes
    }

    func sizes(_: GitDiffRequest, in _: URL) async throws(GitError) -> GitDiffSizes {
        sizes
    }

    func hold(_ isHeld: Bool) {
        self.isHeld = isHeld
    }

    func diff(_ request: GitDiffRequest, in _: URL) async throws(GitError) -> GitDiffResult {
        requests.append(request)
        while isHeld, !Task.isCancelled {
            do {
                try await Task.sleep(for: Self.pollInterval)
            } catch {
                break // Cancelled: the loop's own check would end it too.
            }
        }
        return try result.get()
    }
}
