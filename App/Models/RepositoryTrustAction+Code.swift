import CoreKit

/// Which of a repository's own code (`RepositoryCodeReport`) the git command behind each action can run, so the trust
/// step asks only when that command would run some of it (audit 0.1.10 D1). From git's `githooks(5)` and the
/// commands Kite runs: `add` / `restore --staged` / `reset` write the index; `restore` (discard) is a path checkout;
/// `commit` runs the commit hooks, `gc --auto` and ref updates; `switch` / `switch -c` / `stash push` / `worktree add`
/// check out and update refs; `worktree remove` runs `git status` in the worktree, which may write its index.
extension RepositoryTrustAction {
    static let indexHook = "post-index-change"
    static let checkoutHook = "post-checkout"
    static let referenceHook = "reference-transaction"
    static let commitHooks: Set<String> = [
        "pre-commit", "prepare-commit-msg", "commit-msg", "post-commit", "post-rewrite", "pre-auto-gc",
    ]
    static let signingPrefix = "gpg."
    static let filterPrefix = "filter."

    /// The hook names git can run for this action.
    var hookNames: Set<String> {
        switch self {
        case .stage, .unstage: [Self.indexHook]
        case .discard: [Self.indexHook, Self.checkoutHook]
        case .commit: Self.commitHooks.union([Self.indexHook, Self.referenceHook])
        case .switchBranch, .stashAndSwitch, .createBranch, .addWorktree:
            [Self.indexHook, Self.checkoutHook, Self.referenceHook]
        case .removeWorktree: [Self.indexHook]
        }
    }

    /// The items of `report` this action's git command can run: its hooks (with the repository's hooks folder when
    /// one of them is in it), signing programs on commit, and filter drivers on every action (each one refreshes the
    /// index).
    /// Diff and merge drivers run on none of these actions.
    func code(in report: RepositoryCodeReport) -> [RepositoryCodeItem] {
        let hooks = hookNames
        let runsAHook = report.items.contains { $0.kind == .hook && hooks.contains($0.name) }
        return report.items.filter { item in
            switch item.kind {
            case .hook: hooks.contains(item.name)
            case .hooksPath: runsAHook
            case .command: runs(command: item.name)
            }
        }
    }

    private func runs(command key: String) -> Bool {
        if key.hasPrefix(Self.signingPrefix) {
            return self == .commit
        }
        return key.hasPrefix(Self.filterPrefix)
    }
}
