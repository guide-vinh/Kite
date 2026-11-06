/// The git work of the branch popup that can fail: it names what the failure stopped (`BranchPopupText.failure`).
enum BranchGitStep: Sendable, Equatable, CaseIterable {
    /// Reading the branches for the list.
    case listing
    /// `git switch -c`.
    case creating
    /// `git switch`.
    case switching
    /// `git stash push`, before the switch of "Stash and switch".
    case stashing
}
