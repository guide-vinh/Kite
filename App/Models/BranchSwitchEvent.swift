import CoreKit

/// What happens to the switch flow (`BranchSwitchFlow`).
enum BranchSwitchEvent: Sendable, Equatable {
    /// ↩ on a row, or Create.
    case start(BranchSwitchTarget)
    /// `Timing.gitProgressDelay` passed with git still running.
    case progressDelayElapsed
    /// The running command succeeded.
    case succeeded
    /// The running command failed.
    case failed(GitError)
    /// Cancel or esc, on whatever card is up.
    case cancel
    /// "Stash and switch…" on the refused card.
    case requestStash
    /// "Stash and switch" on the confirmation card: the only event that may lead to `stashAndSwitch`.
    case confirmStash
    /// Retry on an error card: a plain switch, never a stash, so a retry cannot skip the confirmation.
    case retry
}
