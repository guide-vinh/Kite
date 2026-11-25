/// What the user agreed to lose when removing a worktree, from the dialog they confirmed. The service runs the removal
/// only when this matches its fresh check (`GitWorktreeRemovalCheck.requiredConsent`); otherwise it refuses, so a
/// worktree that changed after the dialog is never removed on a consent given for something else.
public enum GitWorktreeRemovalConsent: Sendable, Equatable {
    /// Nothing is lost: no uncommitted changes, no commits outside the base. The one confirmation dialog.
    case clean
    /// No uncommitted changes, but commits outside the base. Only the folder goes; the commits stay on the branch.
    /// After the second dialog, which names the commits. Git runs without `--force`.
    case keepingUnmergedCommits
    /// Uncommitted changes (tracked or untracked) are deleted for good; any unmerged commits stay on the branch.
    /// After the second dialog, which names the files. The only consent that runs git with `--force`.
    case discardingChanges
}
