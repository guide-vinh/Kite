import CoreKit
import Foundation

/// The dialog Remove Worktree… shows now (G5, plan "Removal"). Every step comes from the user's explicit action.
enum WorktreeRemovalStep: Sendable, Equatable {
    /// The main worktree: an alert that says why, no override.
    case refusedMain(GitWorktreeRemovalCheck)
    /// A locked worktree: an alert with the lock's reason; Kite does not unlock, no override.
    case refusedLocked(GitWorktreeRemovalCheck)
    /// Clean, nothing unmerged: "Remove Worktree" (destructive) or Cancel.
    case confirm(GitWorktreeRemovalCheck)
    /// Changed files or unmerged commits: says why it is refused; Cancel (default) or "Remove Anyway…".
    case refused(GitWorktreeRemovalCheck)
    /// The second dialog after "Remove Anyway…": names what is lost; "Delete Changes and Remove" when files change,
    /// "Remove Worktree" when only unmerged commits (which stay on the branch).
    case confirmLoss(GitWorktreeRemovalCheck)

    /// The first dialog for `check` (the decision table).
    static func first(for check: GitWorktreeRemovalCheck) -> WorktreeRemovalStep {
        if check.isMain {
            return .refusedMain(check)
        }
        if check.isLocked {
            return .refusedLocked(check)
        }
        return check.canRemoveWithoutForce ? .confirm(check) : .refused(check)
    }

    /// Whether a button of this dialog (or of the one it leads to) can remove the worktree: the trust step (GITTRUST)
    /// is asked only then.
    var canLeadToRemoval: Bool {
        switch self {
        case .refusedMain, .refusedLocked: false
        case .confirm, .confirmLoss: true
        case let .refused(check): check.canRemoveDiscardingChanges
        }
    }

    var check: GitWorktreeRemovalCheck {
        switch self {
        case let .refusedMain(check), let .refusedLocked(check), let .confirm(check), let .refused(check),
             let .confirmLoss(check):
            check
        }
    }

    /// The second dialog deletes uncommitted files (its button says so).
    var losesChanges: Bool {
        !check.changedFiles.isEmpty
    }
}

/// A Remove Worktree… in progress: which worktree, the window whose view shows its dialogs, and the dialog.
struct WorktreeRemovalPrompt: Sendable, Equatable, Identifiable {
    let id = UUID()
    /// The worktree's top folder.
    var worktree: URL
    /// The project whose window shows the dialogs (where the action was chosen).
    var origin: URL
    var step: WorktreeRemovalStep
}
