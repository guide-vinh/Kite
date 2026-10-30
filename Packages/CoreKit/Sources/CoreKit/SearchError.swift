import Foundation

/// Failures of Quick Open indexing and Find in Files.
public enum SearchError: Error, LocalizedError, Equatable, Sendable {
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

    /// The user-facing message looked up in `bundle`; tests pass a single-language `.lproj` bundle.
    /// Wrapped errors use their own (already localized) message.
    func localizedMessage(bundle: Bundle) -> String {
        switch self {
        case .invalidPattern:
            String(localized: "search.error.invalidPattern", table: "SearchErrors", bundle: bundle)
        case .cancelled:
            String(localized: "search.error.cancelled", table: "SearchErrors", bundle: bundle)
        case let .git(error):
            // `GitError` always provides a description; Foundation's generic text is the safety net.
            error.errorDescription ?? error.localizedDescription
        case let .fileSystem(error):
            // `FileSystemError` always provides a description; Foundation's generic text is the safety net.
            error.errorDescription ?? error.localizedDescription
        }
    }
}
