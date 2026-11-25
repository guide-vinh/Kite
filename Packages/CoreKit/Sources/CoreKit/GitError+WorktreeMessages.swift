import Foundation

extension GitError {
    /// Messages of the worktree cases; reached from `localizedMessage(bundle:)` through `managementMessage`.
    func worktreeMessage(bundle: Bundle) -> String {
        switch self {
        case .worktreeInSubmodule:
            String(localized: "git.error.worktreeInSubmodule", table: "GitErrors", bundle: bundle)
        case let .worktreePathExists(path):
            String(localized: "git.error.worktreePathExists \(path)", table: "GitErrors", bundle: bundle)
        case .worktreeNotFound:
            String(localized: "git.error.worktreeNotFound", table: "GitErrors", bundle: bundle)
        case let .worktreeLocked(reason?):
            String(localized: "git.error.worktreeLocked.reason \(reason)", table: "GitErrors", bundle: bundle)
        case .worktreeLocked(nil):
            String(localized: "git.error.worktreeLocked", table: "GitErrors", bundle: bundle)
        case .worktreeNotRemovable:
            String(localized: "git.error.worktreeNotRemovable", table: "GitErrors", bundle: bundle)
        case .cannotRemoveMainWorktree:
            String(localized: "git.error.cannotRemoveMainWorktree", table: "GitErrors", bundle: bundle)
        case .worktreeFolderCreationFailed:
            String(localized: "git.error.worktreeFolderCreationFailed", table: "GitErrors", bundle: bundle)
        case .worktreeAddFailed:
            String(localized: "git.error.worktreeAddFailed", table: "GitErrors", bundle: bundle)
        case .worktreeRemoveFailed:
            String(localized: "git.error.worktreeRemoveFailed", table: "GitErrors", bundle: bundle)
        case .worktreeBaseNotRecorded:
            String(localized: "git.error.worktreeBaseNotRecorded", table: "GitErrors", bundle: bundle)
        default:
            // Unreachable: every other case is handled by `localizedMessage(bundle:)` or `managementMessage`. Reuse
            // the parse message rather than trapping.
            String(localized: "git.error.parseFailed", table: "GitErrors", bundle: bundle)
        }
    }
}
