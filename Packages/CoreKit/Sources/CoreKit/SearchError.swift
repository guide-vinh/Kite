import Foundation

/// Failures of Quick Open indexing and Find in Files.
public enum SearchError: Error, LocaleMessageError, Equatable, Sendable {
    /// The regular expression could not be compiled (by git or by `NSRegularExpression`).
    case invalidPattern
    /// The calling task was cancelled before the search finished (a newer search replaced it).
    case cancelled
    /// A git command failed (`git grep`, `git ls-files`).
    case git(GitError)
    /// Reading the project folder failed.
    case fileSystem(FileSystemError)

    public var errorDescription: String? {
        localizedMessage(bundle: .module)
    }

    /// The message in `locale`'s language, for a view that passes its `\.locale`.
    public func message(locale: Locale) -> String {
        localizedMessage(bundle: CoreKitLanguageBundle.bundle(for: locale), locale: locale)
    }

    /// The user-facing message looked up in `bundle`; tests pass a single-language `.lproj` bundle.
    /// Wrapped errors use their own message in `locale`'s language.
    func localizedMessage(bundle: Bundle, locale: Locale = .current) -> String {
        switch self {
        case .invalidPattern:
            String(localized: "search.error.invalidPattern", table: "SearchErrors", bundle: bundle, locale: locale)
        case .cancelled:
            String(localized: "search.error.cancelled", table: "SearchErrors", bundle: bundle, locale: locale)
        case let .git(error):
            error.message(locale: locale)
        case let .fileSystem(error):
            error.message(locale: locale)
        }
    }
}
