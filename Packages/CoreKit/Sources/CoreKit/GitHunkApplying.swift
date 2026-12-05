import Foundation

/// Stages, unstages and discards ONE hunk of a file's diff (`git apply` of a one-hunk patch). `repository` is the
/// repository root or any folder inside it. Every call first checks the patch (`git apply --check`): a hunk that no
/// longer matches the file changes nothing and throws `.hunkStale`. No repository hook runs.
public protocol GitHunkApplying: Sendable {
    /// Adds the hunk to the index (`git apply --cached`). The selection's side must be `.unstaged` or `.untracked`.
    /// - Throws: `.hunkStale`, `.hunkConflicted`, `.hunkUnsupported`, `.unsupportedPath` or a general git error.
    func stageHunk(_ selection: GitHunkSelection, in repository: URL) async throws(GitError)

    /// Takes the hunk back out of the index (`git apply --cached -R`); the worktree keeps it. The selection's side
    /// must be `.staged`.
    /// - Throws: as `stageHunk`.
    func unstageHunk(_ selection: GitHunkSelection, in repository: URL) async throws(GitError)

    /// DESTRUCTIVE — callers MUST get user confirmation first. Removes the hunk from the worktree file
    /// (`git apply -R`); the index is not touched. The selection's side must be `.unstaged`.
    /// - Throws: as `stageHunk`; `.hunkUnsupported(.newFile)` for an intent-to-add file, whose one hunk is the file.
    func discardHunkDestructively(_ selection: GitHunkSelection, in repository: URL) async throws(GitError)
}
