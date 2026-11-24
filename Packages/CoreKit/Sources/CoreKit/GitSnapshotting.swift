import Foundation

/// Records the working tree as a tree object and lists what changed since such a snapshot, without touching the
/// user's index, worktree, refs or stash. `repository` is the repository root or any folder inside it.
public protocol GitSnapshotting: Sendable {
    /// - Throws: `.notARepository`, `.snapshotTooLarge` (too many or too large untracked files; no snapshot),
    ///   `.snapshotStorageFailed`, `.parseFailed`, or a general git error.
    func snapshot(of repository: URL) async throws(GitError) -> GitSnapshot

    /// Takes a snapshot of now and lists the paths that differ from `baseline`.
    /// - Throws: as `snapshot(of:)`; a general git error when `baseline` no longer exists.
    func changes(since baseline: GitTreeID, in repository: URL) async throws(GitError) -> GitSessionChanges
}
