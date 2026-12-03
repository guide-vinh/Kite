import CoreKit
import Foundation

/// `FakeGitCommitService.withoutRepositoryHooks()`: forwards to the fake and counts its commits as hookless.
struct FakeHooklessGitCommitService: GitCommitting {
    let base: FakeGitCommitService

    func withoutRepositoryHooks() -> any GitCommitting {
        self
    }

    func commit(message: String, amend: Bool, in repository: URL) async throws(GitError) -> GitCommitResult {
        await base.noteHookless()
        return try await base.commit(message: message, amend: amend, in: repository)
    }

    func lastCommit(in repository: URL) async throws(GitError) -> GitCommitSummary? {
        try await base.lastCommit(in: repository)
    }

    func isIdentityConfigured(in repository: URL) async throws(GitError) -> Bool {
        try await base.isIdentityConfigured(in: repository)
    }

    func pendingMergeMessage(in repository: URL) async throws(GitError) -> String? {
        try await base.pendingMergeMessage(in: repository)
    }
}
