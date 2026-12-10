import CoreKit
import Foundation

/// Why New AI Session in New Worktree… or Remove Worktree… is disabled (G5): the menu item's help, as Review Session
/// Changes shows its reason. From the `Git` string table.
enum WorktreeUnavailableReason: Sendable, Equatable {
    case noProject
    /// The project's worktree facts are still being read.
    case reading
    case notRepository
    /// New worktrees are refused in a submodule (the sibling folder would sit inside the superproject).
    case submodule
    /// The project's terminal cannot open a tab yet (its shell environment is not ready).
    case cannotOpenTab
    /// Remove Worktree… on the main worktree.
    case mainWorktree
    /// Remove Worktree… on a folder that is not in a repository.
    case notWorktree
    /// Another worktree action is running.
    case busy
    /// The facts could not be read.
    case failed(GitError)

    func text(bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch self {
        case .noProject:
            String(localized: "git.worktree.unavailable.noProject", table: "Git", bundle: bundle, locale: locale)
        case .reading:
            String(localized: "git.worktree.unavailable.reading", table: "Git", bundle: bundle, locale: locale)
        case .notRepository:
            String(localized: "git.worktree.unavailable.notRepository", table: "Git", bundle: bundle, locale: locale)
        case .submodule:
            String(localized: "git.worktree.unavailable.submodule", table: "Git", bundle: bundle, locale: locale)
        case .cannotOpenTab:
            String(localized: "git.worktree.unavailable.cannotOpenTab", table: "Git", bundle: bundle, locale: locale)
        case .mainWorktree:
            String(localized: "git.worktree.unavailable.mainWorktree", table: "Git", bundle: bundle, locale: locale)
        case .notWorktree:
            String(localized: "git.worktree.unavailable.notWorktree", table: "Git", bundle: bundle, locale: locale)
        case .busy:
            String(localized: "git.worktree.unavailable.busy", table: "Git", bundle: bundle, locale: locale)
        case let .failed(error):
            error.message(locale: locale)
        }
    }
}
