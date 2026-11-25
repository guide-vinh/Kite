/// What the Changes panel lists (FR-GIT-23): the whole working tree, what the AI session changed, or (a linked
/// worktree, G5-C) what differs from the merge base with its base branch.
enum ChangesFilter: Sendable, Equatable, Identifiable {
    case all
    case session
    case base

    var id: Self {
        self
    }

    /// The choices the panel offers, in order: "All changes", "This session" while there is a session target, and
    /// "Against <base>" while the project is a linked worktree with a base.
    static func choices(hasSession: Bool, hasBase: Bool) -> [ChangesFilter] {
        [.all] + (hasSession ? [.session] : []) + (hasBase ? [.base] : [])
    }
}
