import Foundation

/// Errors from git operations.
public enum GitError: Error, LocaleMessageError, Equatable, Sendable {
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
    /// A worktree cannot be added to a submodule: its sibling folder would sit inside the superproject's worktree.
    case worktreeInSubmodule
    /// The folder a new worktree would use exists already. `path`: that folder, for display.
    case worktreePathExists(path: String)
    /// The folder is not one of the repository's worktrees.
    case worktreeNotFound
    /// A locked worktree is never removed (Kite never unlocks). `reason` as given to `git worktree lock --reason`.
    case worktreeLocked(reason: String?)
    /// Removal needs the user's second confirmation: uncommitted files or commits its base branch does not have.
    case worktreeNotRemovable(changedFileCount: Int, unmergedCommitCount: Int)
    case cannotRemoveMainWorktree
    /// The folder that holds new worktrees could not be created.
    case worktreeFolderCreationFailed
    /// `git worktree add` failed. `output`: git's stdout + stderr (lossy UTF-8, capped), NOT part of
    /// `errorDescription`, never parsed, never logged.
    case worktreeAddFailed(output: String)
    /// `git worktree remove` failed. `output` as for `worktreeAddFailed`.
    case worktreeRemoveFailed(output: String)
    /// The worktree was created, but its base branch could not be recorded; the main worktree's branch is used.
    case worktreeBaseNotRecorded
    /// The hunk no longer matches the file (it changed after the diff was shown); nothing was changed.
    case hunkStale
    /// The file has a merge conflict; hunks of it cannot be staged, unstaged or discarded until it is resolved.
    case hunkConflicted
    /// The hunk action was refused before git ran.
    case hunkUnsupported(GitHunkUnsupportedReason)

    public var errorDescription: String? {
        localizedMessage(bundle: .module)
    }

    /// The message in `locale`'s language, for a view that passes its `\.locale`.
    public func message(locale: Locale) -> String {
        localizedMessage(bundle: CoreKitLanguageBundle.bundle(for: locale), locale: locale)
    }

    /// The user-facing message looked up in `bundle`; tests pass a single-language `.lproj` bundle. `parseFailed`'s
    /// `detail` and the `output` of `commitFailed`, `switchFailed` and the worktree failures are deliberately not
    /// part of the message.
    /// `processFailed` uses the wrapped `ProcessError`'s own message in `locale`'s language.
    func localizedMessage(bundle: Bundle, locale: Locale = .current) -> String {
        switch self {
        case .notARepository:
            String(localized: "git.error.notARepository", table: "GitErrors", bundle: bundle, locale: locale)
        case .parseFailed:
            String(localized: "git.error.parseFailed", table: "GitErrors", bundle: bundle, locale: locale)
        case let .commandFailed(exitCode):
            String(
                localized: "git.error.commandFailed \(Int(exitCode))",
                table: "GitErrors", bundle: bundle, locale: locale
            )
        case .gitNotFound:
            String(localized: "git.error.gitNotFound", table: "GitErrors", bundle: bundle, locale: locale)
        case let .processFailed(error):
            error.message(locale: locale)
        default:
            managementMessage(bundle: bundle, locale: locale)
        }
    }

    /// Messages of the branch, index and commit cases.
    private func managementMessage(bundle: Bundle, locale: Locale) -> String {
        switch self {
        case .wouldOverwrite:
            String(localized: "git.error.wouldOverwrite", table: "GitErrors", bundle: bundle, locale: locale)
        case let .branchNotFound(name):
            String(localized: "git.error.branchNotFound \(name)", table: "GitErrors", bundle: bundle, locale: locale)
        case let .branchAlreadyExists(name):
            String(
                localized: "git.error.branchAlreadyExists \(name)",
                table: "GitErrors", bundle: bundle, locale: locale
            )
        case let .invalidBranchName(name):
            String(localized: "git.error.invalidBranchName \(name)", table: "GitErrors", bundle: bundle, locale: locale)
        case .inProgressOperation:
            String(localized: "git.error.inProgressOperation", table: "GitErrors", bundle: bundle, locale: locale)
        case .noCommits:
            String(localized: "git.error.noCommits", table: "GitErrors", bundle: bundle, locale: locale)
        case .nothingToCommit:
            String(localized: "git.error.nothingToCommit", table: "GitErrors", bundle: bundle, locale: locale)
        case .emptyCommitMessage:
            String(localized: "git.error.emptyCommitMessage", table: "GitErrors", bundle: bundle, locale: locale)
        case .commitFailed:
            String(localized: "git.error.commitFailed", table: "GitErrors", bundle: bundle, locale: locale)
        case .switchFailed:
            String(localized: "git.error.switchFailed", table: "GitErrors", bundle: bundle, locale: locale)
        case .switchFailedAfterStash:
            String(localized: "git.error.switchFailedAfterStash", table: "GitErrors", bundle: bundle, locale: locale)
        case .unsupportedPath:
            String(localized: "git.error.unsupportedPath", table: "GitErrors", bundle: bundle, locale: locale)
        case let .snapshotTooLarge(fileCount, _):
            String(
                localized: "git.error.snapshotTooLarge \(fileCount)",
                table: "GitErrors", bundle: bundle, locale: locale
            )
        case .snapshotStorageFailed:
            String(localized: "git.error.snapshotStorageFailed", table: "GitErrors", bundle: bundle, locale: locale)
        default:
            worktreeMessage(bundle: bundle, locale: locale)
        }
    }
}
