/// What the popup is switching to.
struct BranchSwitchTarget: Sendable, Equatable {
    /// How the switch reaches the branch.
    enum Action: Sendable, Equatable {
        /// `git switch <name>`.
        case existing
        /// `git switch -c <name>`.
        case create
    }

    let name: String
    let action: Action

    /// The git work this target runs.
    var step: BranchGitStep {
        action == .create ? .creating : .switching
    }
}
