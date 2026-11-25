/// How the rail shows linked worktrees (G5-C phase 1, a design call between two variants). An internal switch for the
/// renders, not a user setting; phase 2 keeps one variant and removes this.
enum ProjectRailWorktreeStyle: Sendable, Equatable, CaseIterable {
    /// Variant A: each linked worktree is a normal tile in rail order, marked with a branch glyph.
    case ownTiles
    /// Variant B: linked worktrees sit under their main repository's tile as children; a worktree whose main
    /// repository is not open shows as in A.
    case grouped
}
