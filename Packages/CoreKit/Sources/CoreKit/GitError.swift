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
    /// A branch switch was refused because it would overwrite local changes. `files`: display paths, sorted.
    case wouldOverwrite(files: [String])
    case branchNotFound(name: String)
    case branchAlreadyExists(name: String)
    case invalidBranchName(name: String)
    /// A merge or rebase in progress blocks the action.
    case inProgressOperation(GitOperation)
    /// The action needs at least one commit on the current branch.
    case noCommits
    case nothingToCommit
    case emptyCommitMessage
    /// `git commit` failed (e.g. a hook rejected it). `output` is git's stdout + stderr (lossy UTF-8, capped); it is
    /// NOT part of `errorDescription` (the UI shows it separately) and must never be logged.
    case commitFailed(output: String)
    /// `git switch` failed for a reason other than conflicting local changes (a lock file, a failing hook). `output` is
    /// git's stdout + stderr (lossy UTF-8, capped); it is NOT part of `errorDescription` (the UI shows it separately),
    /// is never parsed and must never be logged.
    case switchFailed(output: String)
    /// Changes were stashed, but the switch then failed; the changes are in the stash list.
    case switchFailedAfterStash
    /// A path that is not valid UTF-8 would have to be passed on git's command line.
    case unsupportedPath
    /// A session snapshot was refused: the untracked, not ignored files to record exceed the snapshot limits
    /// (`fileCount` files, `totalBytes` bytes, counting only files below the per-file limit).
    case snapshotTooLarge(fileCount: Int, totalBytes: Int64)
    /// The private temporary index for a session snapshot could not be created or seeded.
    case snapshotStorageFailed

    public var errorDescription: String? {
        localizedMessage(bundle: .module)
    }

    /// The user-facing message looked up in `bundle`; tests pass a single-language `.lproj` bundle. `parseFailed`'s
    /// `detail` and the `output` of `commitFailed` and `switchFailed` are deliberately not part of the message.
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
        default:
            managementMessage(bundle: bundle)
        }
    }

    /// Messages of the branch, index and commit cases.
    private func managementMessage(bundle: Bundle) -> String {
        switch self {
        case .wouldOverwrite:
            String(localized: "git.error.wouldOverwrite", table: "GitErrors", bundle: bundle)
        case let .branchNotFound(name):
            String(localized: "git.error.branchNotFound \(name)", table: "GitErrors", bundle: bundle)
        case let .branchAlreadyExists(name):
            String(localized: "git.error.branchAlreadyExists \(name)", table: "GitErrors", bundle: bundle)
        case let .invalidBranchName(name):
            String(localized: "git.error.invalidBranchName \(name)", table: "GitErrors", bundle: bundle)
        case .inProgressOperation:
            String(localized: "git.error.inProgressOperation", table: "GitErrors", bundle: bundle)
        case .noCommits:
            String(localized: "git.error.noCommits", table: "GitErrors", bundle: bundle)
        case .nothingToCommit:
            String(localized: "git.error.nothingToCommit", table: "GitErrors", bundle: bundle)
        case .emptyCommitMessage:
            String(localized: "git.error.emptyCommitMessage", table: "GitErrors", bundle: bundle)
        case .commitFailed:
            String(localized: "git.error.commitFailed", table: "GitErrors", bundle: bundle)
        case .switchFailed:
            String(localized: "git.error.switchFailed", table: "GitErrors", bundle: bundle)
        case .switchFailedAfterStash:
            String(localized: "git.error.switchFailedAfterStash", table: "GitErrors", bundle: bundle)
        case .unsupportedPath:
            String(localized: "git.error.unsupportedPath", table: "GitErrors", bundle: bundle)
        case let .snapshotTooLarge(fileCount, _):
            String(localized: "git.error.snapshotTooLarge \(fileCount)", table: "GitErrors", bundle: bundle)
        case .snapshotStorageFailed:
            String(localized: "git.error.snapshotStorageFailed", table: "GitErrors", bundle: bundle)
        case .notARepository, .parseFailed, .commandFailed, .gitNotFound, .processFailed:
            // Unreachable: `localizedMessage(bundle:)` handles these before calling here. Reuse the parse message
            // rather than trapping.
            String(localized: "git.error.parseFailed", table: "GitErrors", bundle: bundle)
        }
    }
}
