import Foundation

extension GitError {
    /// Messages of the worktree cases; reached from `localizedMessage(bundle:)` through `managementMessage`.
    func worktreeMessage(bundle: Bundle, locale: Locale) -> String {
        switch self {
        case .worktreeInSubmodule:
            String(localized: "git.error.worktreeInSubmodule", table: "GitErrors", bundle: bundle, locale: locale)
        case let .worktreePathExists(path):
            String(
                localized: "git.error.worktreePathExists \(path)",
                table: "GitErrors", bundle: bundle, locale: locale
            )
        case .worktreeNotFound:
            String(localized: "git.error.worktreeNotFound", table: "GitErrors", bundle: bundle, locale: locale)
        case let .worktreeLocked(reason?):
            String(
                localized: "git.error.worktreeLocked.reason \(reason)",
                table: "GitErrors", bundle: bundle, locale: locale
            )
        case .worktreeLocked(nil):
            String(localized: "git.error.worktreeLocked", table: "GitErrors", bundle: bundle, locale: locale)
        case .worktreeNotRemovable:
            String(localized: "git.error.worktreeNotRemovable", table: "GitErrors", bundle: bundle, locale: locale)
        case .cannotRemoveMainWorktree:
            String(localized: "git.error.cannotRemoveMainWorktree", table: "GitErrors", bundle: bundle, locale: locale)
        case .worktreeFolderCreationFailed:
            String(
                localized: "git.error.worktreeFolderCreationFailed",
                table: "GitErrors", bundle: bundle, locale: locale
            )
        case .worktreeAddFailed:
            String(localized: "git.error.worktreeAddFailed", table: "GitErrors", bundle: bundle, locale: locale)
        case .worktreeRemoveFailed:
            String(localized: "git.error.worktreeRemoveFailed", table: "GitErrors", bundle: bundle, locale: locale)
        case .worktreeBaseNotRecorded:
            String(localized: "git.error.worktreeBaseNotRecorded", table: "GitErrors", bundle: bundle, locale: locale)
        default:
            // Unreachable: every other case is handled by `localizedMessage(bundle:)` or `managementMessage`. Reuse
            // the parse message rather than trapping.
            String(localized: "git.error.parseFailed", table: "GitErrors", bundle: bundle, locale: locale)
        }
    }
}
