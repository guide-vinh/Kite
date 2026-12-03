import Foundation

/// Stages, unstages and discards changes. `repository` is the repository root or any folder inside it;
/// paths are repository-relative. An empty path list runs nothing.
public protocol GitIndexManaging: Sendable {
    /// The same service, but its commands run no repository hook (the trust step's "Run Without Repository Hooks").
    func withoutRepositoryHooks() -> any GitIndexManaging

    func stage(_ paths: [GitRepositoryPath], in repository: URL) async throws(GitError)
    /// For a staged rename pass both the new and the original path.
    func unstage(_ paths: [GitRepositoryPath], in repository: URL) async throws(GitError)
    func stageAll(in repository: URL) async throws(GitError)
    func unstageAll(in repository: URL) async throws(GitError)
    /// DESTRUCTIVE — callers MUST get user confirmation first. Restores tracked files' worktree content from the
    /// index (`git restore --worktree`); staged content is kept. Untracked paths are not deleted.
    func discardWorktreeChangesDestructively(_ paths: [GitRepositoryPath], in repository: URL) async throws(GitError)
    /// DESTRUCTIVE — callers MUST get user confirmation first. Permanently deletes the given UNTRACKED files
    /// (`git clean -f`); tracked and ignored files are never touched.
    /// - Throws: `.unsupportedPath` when a path is not valid UTF-8 (then nothing is deleted).
    func deleteUntrackedFilesDestructively(_ paths: [GitRepositoryPath], in repository: URL) async throws(GitError)
}
