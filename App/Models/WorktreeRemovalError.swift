import CoreKit
import Foundation

/// Why Remove Worktree… stopped after its confirmation (G5): git failed, or the worktree's project could not be closed
/// first (its window never answered the close request), in which case nothing was removed.
enum WorktreeRemovalError: Error, LocaleMessageError, Equatable {
    case git(GitError)
    /// The project at `path` stayed open; the worktree was not removed.
    case projectNotClosed(path: String)

    var errorDescription: String? {
        message(bundle: .main, locale: .current)
    }

    /// The message in `locale`'s language (the banner's `\.locale`).
    func message(locale: Locale) -> String {
        message(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
    }

    /// `bundle` selects the language (a `.lproj` in tests); a git error takes `locale`'s language.
    func message(bundle: Bundle, locale: Locale) -> String {
        switch self {
        case let .git(error):
            error.message(locale: locale)
        case let .projectNotClosed(path):
            String(
                localized: "git.worktree.remove.notClosed",
                defaultValue: """
                “\((path as NSString).abbreviatingWithTildeInPath)” could not be closed, so its worktree was not \
                removed. Close its window, then try again.
                """,
                table: "Git", bundle: bundle, locale: locale
            )
        }
    }
}
