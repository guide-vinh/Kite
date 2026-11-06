import CoreKit
import Foundation

/// The git services no fake-based workspace test reaches yet (diff, staging, commit): each call fails.
struct UnusedGitWriteServices: GitDiffProviding, GitIndexManaging, GitCommitting {
    func diff(_: GitDiffRequest, in _: URL) async throws(GitError) -> GitDiffResult {
        throw .gitNotFound
    }

    func stage(_: [GitRepositoryPath], in _: URL) async throws(GitError) {
        throw .gitNotFound
    }

    func unstage(_: [GitRepositoryPath], in _: URL) async throws(GitError) {
        throw .gitNotFound
    }

    func stageAll(in _: URL) async throws(GitError) {
        throw .gitNotFound
    }

    func unstageAll(in _: URL) async throws(GitError) {
        throw .gitNotFound
    }

    func discardWorktreeChangesDestructively(_: [GitRepositoryPath], in _: URL) async throws(GitError) {
        throw .gitNotFound
    }

    func deleteUntrackedFilesDestructively(_: [GitRepositoryPath], in _: URL) async throws(GitError) {
        throw .gitNotFound
    }

    func commit(message _: String, amend _: Bool, in _: URL) async throws(GitError) -> GitCommitResult {
        throw .gitNotFound
    }
}
