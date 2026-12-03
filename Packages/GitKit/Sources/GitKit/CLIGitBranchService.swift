import CoreKit
import Foundation

/// `GitBranchManaging` backed by the git CLI (`for-each-ref`, `switch`, `stash push`, `branch`).
/// Never parses stderr: switch conflicts are re-queried (`SwitchConflictFinder`).
public struct CLIGitBranchService: GitBranchManaging {
    static let forEachRefSubcommand = "for-each-ref"
    static let branchListArguments = [
        "--sort=-committerdate", "--format=\(GitBranchListParser.format)", GitRefQueries.branchRefPrefix,
    ]
    static let switchSubcommand = "switch"
    static let noGuessOption = "--no-guess"
    static let createOption = "-c"
    static let branchSubcommand = "branch"
    static let stashSubcommand = "stash"
    static let stashArguments = ["push", "--include-untracked", "-m"]
    static let checkRefFormatSubcommand = "check-ref-format"
    static let branchNameOption = "--branch"
    static let optionPrefix = "-"
    /// `git check-ref-format --branch @` accepts `@`, but `git switch @` means HEAD.
    static let headShorthand = "@"
    static let lineTerminator = UInt8(ascii: "\n")

    /// The stash entry's message: English git metadata (shown by `git stash list`), not localized UI text. The
    /// confirmation card names the stash this way (spec §3, `git.switch.stash.confirm.message`), so it must match.
    static func stashMessage(switchingTo name: String) -> String {
        "kite: switch to \(name)"
    }

    private var commands: GitCommandRunner

    public init(
        runner: any ProcessRunner,
        locator: any ExecutableLocating,
        environment: ShellEnvironment,
        loggerFactory: LoggerFactory
    ) {
        commands = GitCommandRunner(
            runner: runner, locator: locator, environment: environment,
            logger: loggerFactory.logger(for: .gitKit)
        )
    }

    private var refs: GitRefQueries {
        GitRefQueries(commands: commands)
    }

    public func withoutRepositoryHooks() -> any GitBranchManaging {
        var copy = self
        copy.commands = commands.withoutRepositoryHooks()
        return copy
    }

    public func branches(in repository: URL) async throws(GitError) -> [GitBranch] {
        let location = try await RepositoryProbe(commands: commands).locate(repository)
        let result = try await commands.run(
            Self.forEachRefSubcommand, arguments: Self.branchListArguments, in: location.root,
            timeout: GitKitTiming.branchListTimeout
        )
        guard result.succeeded else { throw GitFailureClassifier.error(for: result) }
        return try GitBranchListParser().parse(result.standardOutput)
    }

    public func switchBranch(to name: String, in repository: URL) async throws(GitError) {
        let root = try await preparedSwitch(to: name, in: repository)
        try await switchExisting(to: name, in: root)
    }

    public func stashAndSwitch(to name: String, in repository: URL) async throws(GitError) -> GitStashSwitchOutcome {
        let root = try await preparedSwitch(to: name, in: repository)
        let stashBefore = try await refs.objectName(of: GitRefQueries.stashRef, in: root)
        let result = try await commands.run(
            Self.stashSubcommand, arguments: Self.stashArguments + [Self.stashMessage(switchingTo: name)],
            in: root, timeout: GitKitTiming.stashTimeout, readOnly: false, runsRepositoryHooks: true
        )
        guard result.succeeded else { throw GitFailureClassifier.error(for: result) }
        let didStash = try await refs.objectName(of: GitRefQueries.stashRef, in: root) != stashBefore
        do {
            try await switchExisting(to: name, in: root)
        } catch {
            throw didStash ? .switchFailedAfterStash : error
        }
        return GitStashSwitchOutcome(didStash: didStash)
    }

    public func createBranch(named name: String, switchToIt: Bool, in repository: URL) async throws(GitError) {
        try Self.rejectUnusableName(name)
        let location = try await RepositoryProbe(commands: commands).locate(repository)
        let root = location.root
        try await validateNewBranchName(name, in: root)
        guard try await !refs.branchExists(name, in: root) else { throw .branchAlreadyExists(name: name) }
        let arguments: [String]
        if switchToIt {
            guard location.operation == .none else { throw .inProgressOperation(location.operation) }
            arguments = [Self.switchSubcommand, Self.createOption, name]
        } else {
            guard try await !refs.isHeadUnborn(in: root) else { throw .noCommits }
            arguments = [Self.branchSubcommand, name]
        }
        let result = try await commands.run(
            arguments[0], arguments: Array(arguments.dropFirst()), in: root,
            timeout: GitKitTiming.switchTimeout, readOnly: false, runsRepositoryHooks: true
        )
        guard result.succeeded else {
            throw switchToIt ? GitFailureClassifier.switchError(for: result) : GitFailureClassifier.error(for: result)
        }
    }

    /// Probe → no merge/rebase in progress → the branch exists. Returns the repository root.
    private func preparedSwitch(to name: String, in repository: URL) async throws(GitError) -> URL {
        try Self.rejectUnusableName(name)
        let location = try await RepositoryProbe(commands: commands).locate(repository)
        guard location.operation == .none else { throw .inProgressOperation(location.operation) }
        guard try await refs.branchExists(name, in: location.root) else { throw .branchNotFound(name: name) }
        return location.root
    }

    /// Names rejected before any process runs: empty, a leading `-` (`git switch` / `git branch` would read it as an
    /// option; git never creates such a branch) and `@` (HEAD shorthand).
    static func rejectUnusableName(_ name: String) throws(GitError) {
        guard !name.isEmpty, !name.hasPrefix(optionPrefix), name != headShorthand else {
            throw .invalidBranchName(name: name)
        }
    }

    /// `git switch --no-guess <name>`; on failure, `.wouldOverwrite` when conflicting local changes are found,
    /// otherwise `.switchFailed(output:)` (`GitFailureClassifier.switchError(for:)`).
    private func switchExisting(to name: String, in root: URL) async throws(GitError) {
        let result = try await commands.run(
            Self.switchSubcommand, arguments: [Self.noGuessOption, name], in: root,
            timeout: GitKitTiming.switchTimeout, readOnly: false, runsRepositoryHooks: true
        )
        guard !result.succeeded else { return }
        let headUnborn = try await refs.isHeadUnborn(in: root)
        let files = try await SwitchConflictFinder(commands: commands)
            .conflictingFiles(target: name, headUnborn: headUnborn, in: root)
        throw files.isEmpty ? GitFailureClassifier.switchError(for: result) : .wouldOverwrite(files: files)
    }

    /// Requires `git check-ref-format --branch <name>` to succeed and print exactly `name` (minus one trailing `\n`);
    /// this rejects `@{-1}`-style expansions, which git would resolve to another branch.
    private func validateNewBranchName(_ name: String, in root: URL) async throws(GitError) {
        let result = try await commands.run(
            Self.checkRefFormatSubcommand, arguments: [Self.branchNameOption, name], in: root,
            timeout: GitKitTiming.refQueryTimeout
        )
        var printed = [UInt8](result.standardOutput)
        if printed.last == Self.lineTerminator {
            printed.removeLast()
        }
        // `String` equality is canonical equivalence: on macOS the argument may reach git decomposed (NFD), so git
        // prints `u` + U+0308 for an `ü` typed precomposed. Any other difference (an expansion) is rejected.
        guard result.succeeded, let normalized = String(bytes: printed, encoding: .utf8), normalized == name else {
            throw .invalidBranchName(name: name)
        }
    }
}
