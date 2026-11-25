import CoreKit
import Foundation

/// "Against <base>" (G5-C): the base branch, `git merge-base refs/heads/<base> HEAD`, then
/// `git rev-parse --verify --quiet <commit>^{tree}`. Every value on a command line starts with `refs/`, is `HEAD` or
/// an object id, so none can be read as an option.
public extension CLIGitWorktreeService {
    func baseTree(of worktree: URL) async throws(GitError) -> GitWorktreeBase? {
        let worktrees = try await queries.list(in: worktree)
        let record = try await record(for: worktree, in: worktrees)
        guard let branch = try await base(of: record, main: worktrees[0], in: worktree),
              try await !refs.isHeadUnborn(in: record.path),
              let mergeBase = try await mergeBase(of: branch, in: record.path),
              let tree = try await refs.objectName(of: mergeBase.hex + Self.treePeelSuffix, in: record.path)
        else {
            return nil
        }
        return try GitWorktreeBase(branch: branch, mergeBase: mergeBase, tree: GitTreeID(hex: tree))
    }
}

extension CLIGitWorktreeService {
    static let mergeBaseSubcommand = "merge-base"
    /// Peels a commit to its tree.
    static let treePeelSuffix = "^{tree}"
    /// `git merge-base` exits 1 when the two commits share no history (or HEAD has no commits).
    static let noMergeBaseExitCode: Int32 = 1

    /// The merge base of branch `base` and HEAD in `folder`; `nil` when they share no history.
    func mergeBase(of base: String, in folder: URL) async throws(GitError) -> GitCommitID? {
        let result = try await commands.run(
            Self.mergeBaseSubcommand, arguments: [GitRefQueries.branchRef(base), GitRefQueries.headRef], in: folder,
            timeout: GitKitTiming.mergeBaseTimeout
        )
        if result.status == .exited(Self.noMergeBaseExitCode) {
            return nil
        }
        guard result.succeeded else { throw GitFailureClassifier.error(for: result) }
        return try GitCommitID(hex: GitRefQueries.objectName(result.standardOutput))
    }
}
