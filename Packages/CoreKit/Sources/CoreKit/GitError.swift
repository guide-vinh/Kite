import Foundation

/// Errors from git operations.
public enum GitError: Error, LocalizedError, Equatable, Sendable {
    /// The folder is not inside a git repository.
    case notARepository
    /// Git output could not be parsed. `detail` is a short developer note without paths or file contents;
    /// it is never shown to the user.
    case parseFailed(detail: String)
    /// A git command exited with a non-zero status.
    case commandFailed(exitCode: Int32)

    public var errorDescription: String? {
        localizedMessage(bundle: .module)
    }

    /// The user-facing message looked up in `bundle`; tests pass a single-language `.lproj` bundle.
    /// `parseFailed`'s `detail` is deliberately not part of the message.
    func localizedMessage(bundle: Bundle) -> String {
        switch self {
        case .notARepository:
            String(localized: "git.error.notARepository", table: "GitErrors", bundle: bundle)
        case .parseFailed:
            String(localized: "git.error.parseFailed", table: "GitErrors", bundle: bundle)
        case let .commandFailed(exitCode):
            String(localized: "git.error.commandFailed \(Int(exitCode))", table: "GitErrors", bundle: bundle)
        }
    }
}
