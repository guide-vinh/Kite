/// Where a new worktree's branch starts: the current branch, or a detached commit.
enum WorktreeOrigin: Sendable, Equatable {
    case branch(String)
    case detached(shortID: String)
}
