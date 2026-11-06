import CoreKit

/// Whether Amend may be turned on (git spec §6, brief 29B round 3). Pure.
enum CommitAmendAvailability: Sendable, Equatable {
    /// `ahead`: the commits the branch is ahead of its upstream; `nil` without one (no upstream, detached HEAD).
    case available(ahead: Int?)
    /// An upstream exists and has the last commit: the hint says so.
    case pushed
    /// No commit to amend, or a merge or rebase is running: disabled, with no claim about pushing.
    case unavailable

    init(presentation: GitStatusPresentation?) {
        guard let presentation, presentation.operation == .none else {
            self = .unavailable
            return
        }
        switch presentation.head {
        case .unborn, .unknown:
            self = .unavailable
        case .branch, .detached:
            if let ahead = presentation.aheadBehind?.ahead {
                self = ahead == 0 ? .pushed : .available(ahead: ahead)
            } else {
                self = .available(ahead: nil)
            }
        }
    }

    var isAvailable: Bool {
        if case .available = self {
            return true
        }
        return false
    }
}
