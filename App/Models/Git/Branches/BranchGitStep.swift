/// The git work of the branch popup and the Changes panel that can fail: it names what the failure stopped
/// (`BranchPopupText.failure`).
enum BranchGitStep: Sendable, Equatable, CaseIterable {
    /// Reading the branches for the list.
    case listing
    /// `git switch -c`.
    case creating
    /// `git switch`.
    case switching
    /// `git stash push`, before the switch of "Stash and switch".
    case stashing
    /// `git add`, from the Changes panel.
    case staging
    /// Unstaging, from the Changes panel.
    case unstaging
    /// `git restore --worktree`, from the discard card.
    case discarding
}
