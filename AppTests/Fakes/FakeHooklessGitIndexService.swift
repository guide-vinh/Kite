import CoreKit
import Foundation

/// `FakeGitIndexService.withoutRepositoryHooks()`: forwards to the fake and notes each call as hookless.
struct FakeHooklessGitIndexService: GitIndexManaging {
    let base: FakeGitIndexService

    func withoutRepositoryHooks() -> any GitIndexManaging {
        self
    }

    func stage(_ paths: [GitRepositoryPath], in repository: URL) async throws(GitError) {
        await base.noteHookless(.stage(paths))
        try await base.stage(paths, in: repository)
    }

    func unstage(_ paths: [GitRepositoryPath], in repository: URL) async throws(GitError) {
        await base.noteHookless(.unstage(paths))
        try await base.unstage(paths, in: repository)
    }

    func stageAll(in repository: URL) async throws(GitError) {
        await base.noteHookless(.stageAll)
        try await base.stageAll(in: repository)
    }

    func unstageAll(in repository: URL) async throws(GitError) {
        await base.noteHookless(.unstageAll)
        try await base.unstageAll(in: repository)
    }

    func discardWorktreeChangesDestructively(_ paths: [GitRepositoryPath], in repository: URL) async throws(GitError) {
        await base.noteHookless(.discard(paths))
        try await base.discardWorktreeChangesDestructively(paths, in: repository)
    }

    func deleteUntrackedFilesDestructively(_ paths: [GitRepositoryPath], in repository: URL) async throws(GitError) {
        await base.noteHookless(.delete(paths))
        try await base.deleteUntrackedFilesDestructively(paths, in: repository)
    }
}
