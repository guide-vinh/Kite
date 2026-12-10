/// Where the switch flow is (git spec §3).
enum BranchSwitchPhase: Sendable, Equatable {
    /// The branch list.
    case list
    /// `git switch` is running. `showsProgress`: `Timing.gitProgressDelay` has passed, so the progress card shows.
    case switching(BranchSwitchTarget, showsProgress: Bool)
    /// Git refused: the switch would overwrite `files`.
    case refused(BranchSwitchTarget, files: [String])
    /// The switch failed. The card words `failure` in its `\.locale`'s language; `output` is git's own text, shown
    /// verbatim when present.
    case failed(BranchSwitchTarget, failure: GitStepFailure, output: String?)
    /// "Stash and switch…": waiting for the user's answer. Nothing has run.
    case confirmStash(BranchSwitchTarget, files: [String])
    /// `git stash push`, then `git switch`.
    case stashing(BranchSwitchTarget, showsProgress: Bool)
    /// The changes are stashed but the switch failed.
    case stashKept(BranchSwitchTarget)
    /// The flow is over: the popup closes.
    case closed

    /// The branch list is what the card shows: before the progress delay it stays up while git runs.
    var showsList: Bool {
        switch self {
        case .list, .switching(_, showsProgress: false), .stashing(_, showsProgress: false): true
        default: false
        }
    }

    /// A git command is running.
    var isRunning: Bool {
        switch self {
        case .switching, .stashing: true
        default: false
        }
    }

    /// The progress card is up: the branch button shows its spinner.
    var showsProgress: Bool {
        switch self {
        case .switching(_, showsProgress: true), .stashing(_, showsProgress: true): true
        default: false
        }
    }
}
