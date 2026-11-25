import CoreKit
import Foundation

/// Why Remove Worktree… stopped after its confirmation (G5): git failed, or the worktree's project could not be closed
/// first (its window never answered the close request), in which case nothing was removed.
enum WorktreeRemovalError: Error, LocalizedError, Equatable {
    case git(GitError)
    /// The project at `path` stayed open; the worktree was not removed.
    case projectNotClosed(path: String)

    var errorDescription: String? {
        message()
    }

    /// `bundle` selects the language (a `.lproj` in tests).
    func message(bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch self {
        case let .git(error):
            error.localizedDescription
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
