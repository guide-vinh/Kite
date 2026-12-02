import CoreKit
import Foundation

/// After `git switch` failed, finds the local changes the switch would have overwritten — from exit codes and
/// machine-readable output only, never from git's stderr.
///
/// conflicting = (paths with an index or worktree change, or untracked, in `git status`)
///             ∩ (paths that differ between HEAD and the target branch; every path of the target on an unborn HEAD).
/// This is an approximation of git's own check: it can report a path git would have carried (a change identical to
/// the target's content), and it reports nothing when the switch failed for another reason (e.g. a failing
/// post-checkout hook or a locked index) — then the caller reports the general error.
struct SwitchConflictFinder: Sendable {
    static let statusSubcommand = "status"
    static let statusArguments = ["--porcelain=v2", "-z", "--untracked-files=all"]
    static let diffSubcommand = "diff"
    static let diffArguments = ["--name-only", "-z", "--no-renames"]
    static let lsTreeSubcommand = "ls-tree"
    static let lsTreeArguments = ["-r", "-z", "--name-only"]
    static let endOfOptions = "--"
    static let pathTerminator = UInt8(ascii: "\0")

    private let commands: GitCommandRunner

    init(commands: GitCommandRunner) {
        self.commands = commands
    }

    /// Display paths of the conflicting files, sorted; empty when none were found.
    func conflictingFiles(target name: String, headUnborn: Bool, in root: URL) async throws(GitError) -> [String] {
        let changed = try await changedPaths(in: root)
        guard !changed.isEmpty else { return [] }
        let differing = try await targetPaths(name, headUnborn: headUnborn, in: root)
        return changed.intersection(differing).map(\.displayString).sorted()
    }

    /// Paths (and rename sources) with a staged or unstaged change, and untracked paths.
    private func changedPaths(in root: URL) async throws(GitError) -> Set<GitRepositoryPath> {
        let filterOverrides = try await RepositoryFilterGuard(commands: commands).environment(for: root)
        let result = try await commands.run(
            Self.statusSubcommand, arguments: Self.statusArguments, in: root, timeout: GitKitTiming.statusTimeout,
            extraEnvironment: filterOverrides
        )
        guard result.succeeded else { throw GitFailureClassifier.error(for: result) }
        var paths: Set<GitRepositoryPath> = []
        for change in try GitStatusParser().parse(result.standardOutput).changes
            where change.indexStatus != .unmodified || change.worktreeStatus != .unmodified
        {
            paths.insert(change.repositoryPath)
            if let original = change.originalRepositoryPath {
                paths.insert(original)
            }
        }
        return paths
    }

    private func targetPaths(_ name: String, headUnborn: Bool, in root: URL) async throws(GitError)
        -> Set<GitRepositoryPath>
    {
        let branch = GitRefQueries.branchRef(name)
        let result = if headUnborn {
            try await commands.run(
                Self.lsTreeSubcommand, arguments: Self.lsTreeArguments + [branch], in: root,
                timeout: GitKitTiming.diffTimeout
            )
        } else {
            try await commands.run(
                Self.diffSubcommand,
                arguments: Self.diffArguments + [GitRefQueries.headRef, branch, Self.endOfOptions],
                in: root, timeout: GitKitTiming.diffTimeout
            )
        }
        guard result.succeeded else { throw GitFailureClassifier.error(for: result) }
        return try Self.paths(result.standardOutput)
    }

    /// NUL-terminated, non-empty raw paths.
    static func paths(_ output: Data) throws(GitError) -> Set<GitRepositoryPath> {
        let bytes = [UInt8](output)
        guard let last = bytes.last else { return [] }
        guard last == pathTerminator else { throw .parseFailed(detail: "path list not NUL-terminated") }
        var paths: Set<GitRepositoryPath> = []
        for piece in bytes.dropLast().split(separator: pathTerminator, omittingEmptySubsequences: false) {
            guard !piece.isEmpty else { throw .parseFailed(detail: "empty path in list") }
            paths.insert(GitRepositoryPath(bytes: Array(piece)))
        }
        return paths
    }
}
