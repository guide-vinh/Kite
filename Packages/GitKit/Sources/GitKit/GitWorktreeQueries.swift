import CoreKit
import Foundation

/// The read commands (and the one config write) behind `CLIGitWorktreeService`. Every value Kite passes on a command
/// line here starts with `refs/`, `branch.` or is an object id, so none can be read as an option.
struct GitWorktreeQueries: Sendable {
    static let worktreeSubcommand = "worktree"
    static let listArguments = ["list", "--porcelain", "-z"]
    static let revParseSubcommand = "rev-parse"
    /// `true`/`false`, then the superproject's folder only when the repository is a submodule.
    static let setupArguments = ["--is-bare-repository", "--show-superproject-working-tree"]
    static let toplevelArguments = ["--path-format=absolute", "--show-toplevel"]
    static let bareTrue = "true"
    static let bareFalse = "false"
    static let symbolicRefSubcommand = "symbolic-ref"
    static let symbolicRefArguments = ["-q", "HEAD"]
    static let configSubcommand = "config"
    static let configGetOption = "--get"
    static let forEachRefSubcommand = "for-each-ref"
    static let branchListArguments = ["--format=\(GitBranchListParser.format)", GitRefQueries.branchRefPrefix]
    static let revListSubcommand = "rev-list"
    static let countOption = "--count"
    static let rangeSeparator = ".."
    /// `symbolic-ref -q` when HEAD is detached, `config --get` when the key is absent.
    static let notFoundExitCode: Int32 = 1
    static let lineTerminator = UInt8(ascii: "\n")

    /// `branch.<name>.kiteBase`: the branch a Kite worktree's branch started from. Git removes the section with the
    /// branch.
    static func baseKey(for branch: String) -> String {
        "branch.\(branch).kiteBase"
    }

    let commands: GitCommandRunner

    /// Every worktree, the main one first. - Throws: `.parseFailed` when git lists none.
    func list(in folder: URL) async throws(GitError) -> [GitWorktree] {
        let output = try await succeeded(
            Self.worktreeSubcommand, Self.listArguments, in: folder, timeout: GitKitTiming.worktreeListTimeout
        )
        let worktrees = try GitWorktreeListParser().parse(output)
        guard !worktrees.isEmpty else { throw .parseFailed(detail: "worktree list without main worktree") }
        return worktrees
    }

    /// Whether `folder` is in a bare repository and in a submodule.
    func setup(in folder: URL) async throws(GitError) -> (isBare: Bool, isSubmodule: Bool) {
        let output = try await succeeded(
            Self.revParseSubcommand, Self.setupArguments, in: folder, timeout: GitKitTiming.repositoryProbeTimeout
        )
        let lines = try Self.lines(output)
        guard (1 ... 2).contains(lines.count), [Self.bareTrue, Self.bareFalse].contains(lines[0]) else {
            throw .parseFailed(detail: "rev-parse setup output")
        }
        return (lines[0] == Self.bareTrue, lines.count == 2)
    }

    /// The folder's worktree top level (fails in a bare repository folder).
    func toplevel(in folder: URL) async throws(GitError) -> URL {
        let output = try await succeeded(
            Self.revParseSubcommand, Self.toplevelArguments, in: folder, timeout: GitKitTiming.repositoryProbeTimeout
        )
        let lines = try Self.lines(output)
        guard lines.count == 1 else { throw .parseFailed(detail: "rev-parse toplevel output") }
        return URL(fileURLWithPath: lines[0], isDirectory: true)
    }

    /// The short name of the branch HEAD points at (also when it has no commits); `nil` when detached.
    func headBranch(in folder: URL) async throws(GitError) -> String? {
        let result = try await commands.run(
            Self.symbolicRefSubcommand, arguments: Self.symbolicRefArguments, in: folder,
            timeout: GitKitTiming.refQueryTimeout
        )
        if result.status == .exited(Self.notFoundExitCode) {
            return nil
        }
        guard result.succeeded else { throw GitFailureClassifier.error(for: result) }
        let lines = try Self.lines(result.standardOutput)
        guard lines.count == 1, lines[0].hasPrefix(GitRefQueries.branchRefPrefix) else { return nil }
        return String(lines[0].dropFirst(GitRefQueries.branchRefPrefix.count))
    }

    /// Local branch names, sorted.
    func localBranches(in folder: URL) async throws(GitError) -> [String] {
        let output = try await succeeded(
            Self.forEachRefSubcommand, Self.branchListArguments, in: folder, timeout: GitKitTiming.branchListTimeout
        )
        return try GitBranchListParser().parse(output).map(\.name).sorted()
    }

    /// `branch.<branch>.kiteBase`, or `nil` when absent.
    func recordedBase(of branch: String, in folder: URL) async throws(GitError) -> String? {
        let result = try await commands.run(
            Self.configSubcommand, arguments: [Self.configGetOption, Self.baseKey(for: branch)], in: folder,
            timeout: GitKitTiming.configTimeout
        )
        if result.status == .exited(Self.notFoundExitCode) {
            return nil
        }
        guard result.succeeded else { throw GitFailureClassifier.error(for: result) }
        let lines = try Self.lines(result.standardOutput)
        guard lines.count == 1 else { throw .parseFailed(detail: "config value") }
        return lines[0]
    }

    /// Writes `branch.<branch>.kiteBase = <base>` to the repository's shared config.
    func recordBase(_ base: String, for branch: String, in folder: URL) async throws(GitError) {
        _ = try await succeeded(
            Self.configSubcommand, [Self.baseKey(for: branch), base], in: folder, timeout: GitKitTiming.configTimeout,
            readOnly: false
        )
    }

    /// Commits reachable from `head` but not from branch `base`.
    func unmergedCount(base: String, head: GitCommitID, in folder: URL) async throws(GitError) -> Int {
        let range = GitRefQueries.branchRef(base) + Self.rangeSeparator + head.hex
        let output = try await succeeded(
            Self.revListSubcommand, [Self.countOption, range], in: folder, timeout: GitKitTiming.revListCountTimeout
        )
        let lines = try Self.lines(output)
        guard lines.count == 1, let count = Int(lines[0]), count >= 0 else {
            throw .parseFailed(detail: "rev-list count")
        }
        return count
    }

    private func succeeded(
        _ subcommand: String,
        _ arguments: [String],
        in folder: URL,
        timeout: Duration,
        readOnly: Bool = true
    ) async throws(GitError) -> Data {
        let result = try await commands.run(
            subcommand, arguments: arguments, in: folder, timeout: timeout, readOnly: readOnly
        )
        guard result.succeeded else { throw GitFailureClassifier.error(for: result) }
        return result.standardOutput
    }

    /// Non-empty, newline-terminated, strict UTF-8 lines. A path with a newline fails here (as in `RepositoryProbe`).
    static func lines(_ output: Data) throws(GitError) -> [String] {
        let bytes = [UInt8](output)
        guard bytes.last == lineTerminator else { throw .parseFailed(detail: "output not newline-terminated") }
        var lines: [String] = []
        for piece in bytes.dropLast().split(separator: lineTerminator, omittingEmptySubsequences: false) {
            guard !piece.isEmpty, let line = String(bytes: piece, encoding: .utf8) else {
                throw .parseFailed(detail: "output line")
            }
            lines.append(line)
        }
        return lines
    }
}
