import CoreKit
import Foundation

/// `GitCommitting` that records every call and touches nothing. `hold()` keeps `commit` waiting until `release()`.
actor FakeGitCommitService: GitCommitting {
    struct Call: Equatable {
        let message: String
        let amend: Bool
    }

    static let oid = "a9f3c1e0123456789abcdef0123456789abcdef0"
    static let last = GitCommitSummary(
        oid: "a1b2c3d0123456789abcdef0123456789abcdef0", shortOID: "a1b2c3d",
        subject: "feat(rail): active plate on glass", message: "feat(rail): active plate on glass\n\nThe body."
    )

    private(set) var calls: [Call] = []
    /// Commits made through `withoutRepositoryHooks()` (they are in `calls` too).
    private(set) var hooklessCalls = 0
    private(set) var lastCommitCalls = 0
    private(set) var identityCalls = 0
    private var failure: GitError?
    private var last: Result<GitCommitSummary?, GitError> = .success(FakeGitCommitService.last)
    private var mergeMessage: Result<String?, GitError> = .success(nil)
    private var identity: Result<Bool, GitError> = .success(true)
    private var isHeld = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    nonisolated func withoutRepositoryHooks() -> any GitCommitting {
        FakeHooklessGitCommitService(base: self)
    }

    func noteHookless() {
        hooklessCalls += 1
    }

    func setFailure(_ error: GitError?) {
        failure = error
    }

    func setLast(_ result: Result<GitCommitSummary?, GitError>) {
        last = result
    }

    func setMergeMessage(_ result: Result<String?, GitError>) {
        mergeMessage = result
    }

    func setIdentity(_ result: Result<Bool, GitError>) {
        identity = result
    }

    func hold() {
        isHeld = true
    }

    func release() {
        isHeld = false
        waiters.forEach { $0.resume() }
        waiters = []
    }

    func commit(message: String, amend: Bool, in _: URL) async throws(GitError) -> GitCommitResult {
        calls.append(Call(message: message, amend: amend))
        if isHeld {
            await withCheckedContinuation { waiters.append($0) }
        }
        if let failure {
            throw failure
        }
        return GitCommitResult(oid: Self.oid)
    }

    func lastCommit(in _: URL) async throws(GitError) -> GitCommitSummary? {
        lastCommitCalls += 1
        return try last.get()
    }

    func isIdentityConfigured(in _: URL) async throws(GitError) -> Bool {
        identityCalls += 1
        return try identity.get()
    }

    func pendingMergeMessage(in _: URL) async throws(GitError) -> String? {
        try mergeMessage.get()
    }
}
