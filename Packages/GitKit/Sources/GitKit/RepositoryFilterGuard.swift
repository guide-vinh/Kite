import CoreKit
import Foundation

/// Finds the filter drivers a repository and its populated submodules configure themselves, without running any of
/// them, and returns the environment that switches them off (`GitFilterConfig`).
///
/// Used for the commands Kite runs on its own — the background `git status`, the diff view, the session snapshot's
/// `git add` — and for the read-only checks before a switch or a worktree removal. Commands the user starts explicitly
/// (stage, commit, switch, stash, worktree add) keep the repository's filters, as git in a terminal would.
/// Submodules are included because `git status`, `git diff` and `git add -u` run git inside each populated submodule,
/// with the submodule's own config; the overrides reach those processes through the environment.
struct RepositoryFilterGuard: Sendable {
    static let configSubcommand = "config"
    /// Lists keys only; `git config` reads the config files (and their includes) and runs nothing.
    static let filterKeysArguments = ["--show-scope", "-z", "--name-only", "--get-regexp", "^filter\\."]
    /// `git config --get-regexp` exits 1 when no key matches.
    static let noMatchExitCode: Int32 = 1
    static let lsFilesSubcommand = "ls-files"
    static let stageArguments = ["-z", "--stage"]
    /// The name git looks for in a submodule's folder (a folder or a `gitdir:` file).
    static let gitEntryName = ".git"

    private let commands: GitCommandRunner

    init(commands: GitCommandRunner) {
        self.commands = commands
    }

    /// The overriding environment for git commands run in `root` (empty when nothing needs overriding).
    /// - Throws: a git failure, `.parseFailed` for unreadable output, or `.parseFailed` when more than
    ///   `GitKitLimits.filterGuardMaxRepositories` repositories would have to be checked — the command is then not
    ///   run, rather than run unchecked.
    func environment(for root: URL) async throws(GitError) -> [String: String] {
        var names: Set<String> = []
        var pending = [root]
        var checked = 0
        while let repository = pending.popLast() {
            checked += 1
            guard checked <= GitKitLimits.filterGuardMaxRepositories else {
                throw .parseFailed(detail: "too many submodules to check filters")
            }
            try await names.formUnion(filterNames(in: repository))
            try await pending.append(contentsOf: populatedSubmodules(in: repository))
        }
        return GitFilterConfig.neutralizingEnvironment(names.sorted(), inheritedCount: commands.inheritedConfigCount)
    }

    private func filterNames(in repository: URL) async throws(GitError) -> Set<String> {
        let result = try await commands.run(
            Self.configSubcommand, arguments: Self.filterKeysArguments, in: repository,
            timeout: GitKitTiming.configTimeout
        )
        if result.status == .exited(Self.noMatchExitCode), result.standardOutput.isEmpty {
            return []
        }
        guard result.succeeded else { throw GitFailureClassifier.error(for: result) }
        return try GitFilterConfig.untrustedFilterNames([UInt8](result.standardOutput))
    }

    /// The folders of the submodule entries whose `.git` exists — the ones git descends into. A path that is not
    /// valid UTF-8 cannot exist on APFS or HFS+, so such an entry is never populated.
    private func populatedSubmodules(in repository: URL) async throws(GitError) -> [URL] {
        let result = try await commands.run(
            Self.lsFilesSubcommand, arguments: Self.stageArguments, in: repository,
            timeout: GitKitTiming.lsFilesTimeout
        )
        guard result.succeeded else { throw GitFailureClassifier.error(for: result) }
        return try GitFilterConfig.gitlinkPaths([UInt8](result.standardOutput)).compactMap { path in
            guard let relative = String(bytes: path.bytes, encoding: .utf8) else { return nil }
            let folder = repository.appending(path: relative, directoryHint: .isDirectory)
            let entry = folder.appending(path: Self.gitEntryName, directoryHint: .notDirectory)
            return FileManager.default.fileExists(atPath: entry.path) ? folder : nil
        }
    }
}
