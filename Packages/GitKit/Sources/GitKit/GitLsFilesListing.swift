/// What `git ls-files` reports as present in the worktree, split into files and directories.
struct GitLsFilesListing: Sendable, Equatable {
    /// Paths of files present in the worktree.
    var files: Set<String> = []
    /// Paths (without the trailing `/`) that `--others` reports as one whole directory: an untracked nested
    /// repository.
    var directories: Set<String> = []
}
