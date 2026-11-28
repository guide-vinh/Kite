import CoreKit
import Foundation

/// Why a folder could not be opened as a project.
enum ProjectOpenError: Error, LocaleMessageError, Equatable {
    /// Nothing exists at `path`.
    case notFound(path: String)
    /// `path` exists but is not a directory.
    case notADirectory(path: String)
    /// The folder is the coordinator's hub, and its template could not be written (step 52).
    case hubTemplate(HubTemplateError)
    /// A single file could not be opened and no project window shows the error (FR-PRJ-11).
    case file(FileOpenError)
    /// Remove Worktree… failed and the repository's main project is not open to show it (G5).
    case worktree(WorktreeRemovalError)

    var errorDescription: String? {
        message(bundle: .main, locale: .current)
    }

    /// The message in `locale`'s language (the Welcome banner's `\.locale`).
    func message(locale: Locale) -> String {
        message(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
    }

    private func message(bundle: Bundle, locale: Locale) -> String {
        switch self {
        case let .hubTemplate(error):
            error.message(locale: locale)
        case let .file(error):
            error.message(locale: locale)
        case let .worktree(error):
            error.message(locale: locale)
        case let .notFound(path):
            String(
                localized: "error.project.notFound",
                defaultValue: "The folder “\(Self.displayPath(path))” could not be found.",
                bundle: bundle, locale: locale
            )
        case let .notADirectory(path):
            String(
                localized: "error.project.notADirectory",
                defaultValue: "“\(Self.displayPath(path))” is not a folder.",
                bundle: bundle, locale: locale
            )
        }
    }

    private static func displayPath(_ path: String) -> String {
        (path as NSString).abbreviatingWithTildeInPath
    }
}
