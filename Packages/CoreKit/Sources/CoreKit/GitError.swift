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
    /// No `git` executable is on the resolved environment's `PATH`.
    case gitNotFound
    /// Git could not be run to completion (launch failure, timeout, cancellation).
    case processFailed(ProcessError)

    public var errorDescription: String? {
        localizedMessage(bundle: .module)
    }

    /// The user-facing message looked up in `bundle`; tests pass a single-language `.lproj` bundle.
    /// `parseFailed`'s `detail` is deliberately not part of the message.
    /// `processFailed` uses the wrapped `ProcessError`'s own (already localized) message.
    func localizedMessage(bundle: Bundle) -> String {
        switch self {
        case .notARepository:
            String(localized: "git.error.notARepository", table: "GitErrors", bundle: bundle)
        case .parseFailed:
            String(localized: "git.error.parseFailed", table: "GitErrors", bundle: bundle)
        case let .commandFailed(exitCode):
            String(localized: "git.error.commandFailed \(Int(exitCode))", table: "GitErrors", bundle: bundle)
        case .gitNotFound:
            String(localized: "git.error.gitNotFound", table: "GitErrors", bundle: bundle)
        case let .processFailed(error):
            // `ProcessError` always provides a description; Foundation's generic text is the safety net.
            error.errorDescription ?? error.localizedDescription
        }
    }
}
