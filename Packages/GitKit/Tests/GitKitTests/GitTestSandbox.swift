import CoreKit
import Foundation
@testable import GitKit
import os
import ProcessKit
import Testing

/// A temp directory plus an environment that isolates real git from the developer's machine:
/// no system/global config, `HOME` inside the sandbox, fixed identity, and a ceiling so no repository
/// above the sandbox can be found. Git is located on `PATH` at runtime, never by a literal path.
struct GitTestSandbox {
    static let setupTimeout: Duration = .seconds(30)
    static let subsystem = "GitKitTests"
    /// Child processes the whole test run keeps alive at once: one per core, so no git call queues behind the others
    /// inside its own timeout (`SlotLimitedProcessRunner`).
    private static let processSlots = ProcessSlots(limit: ProcessInfo.processInfo.activeProcessorCount)

    /// The sandbox as `FileManager` reports it (on macOS usually `/var/...`).
    let directory: URL
    /// The same directory with every symlink resolved by `realpath` (on macOS `/private/var/...`).
    let realDirectory: URL
    let environment: ShellEnvironment
    let git: URL
    /// The runner of every git call of the tests: bounded by `processSlots`.
    let runner: SlotLimitedProcessRunner

    init() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("GitKitTests-\(UUID().uuidString)", isDirectory: true)
        let home = directory.appendingPathComponent("home", isDirectory: true)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        let globalConfig = directory.appendingPathComponent("empty-gitconfig")
        try Data().write(to: globalConfig)
        realDirectory = try Self.realPath(directory)
        let parent = directory.deletingLastPathComponent().path
        let realParent = realDirectory.deletingLastPathComponent().path
        let variables = [
            "PATH": ProcessInfo.processInfo.environment["PATH"] ?? "",
            "HOME": home.path,
            "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_CONFIG_GLOBAL": globalConfig.path,
            "GIT_CEILING_DIRECTORIES": "\(parent):\(realParent)",
            "GIT_AUTHOR_NAME": "Kite Tests",
            "GIT_AUTHOR_EMAIL": "tests@kite.invalid",
            "GIT_COMMITTER_NAME": "Kite Tests",
            "GIT_COMMITTER_EMAIL": "tests@kite.invalid",
        ]
        environment = ShellEnvironment(shell: nil, variables: variables, source: .loginShell)
        git = try #require(PathExecutableLocator().locate("git", in: environment), "git must be on PATH")
        runner = SlotLimitedProcessRunner(
            base: FoundationProcessRunner(logger: Logger(subsystem: Self.subsystem, category: "sandbox")),
            slots: Self.processSlots
        )
    }

    func makeService() -> CLIGitService {
        CLIGitService(
            runner: runner, locator: PathExecutableLocator(), environment: environment,
            loggerFactory: LoggerFactory(subsystem: Self.subsystem)
        )
    }

    func makeIgnoreChecker(
        maxPaths: Int = GitKitLimits.checkIgnoreMaxPathsPerBatch,
        maxBytes: Int = GitKitLimits.checkIgnoreMaxInputBytesPerBatch
    ) -> CLIIgnoreChecker {
        CLIIgnoreChecker(
            runner: runner, locator: PathExecutableLocator(), environment: environment,
            loggerFactory: LoggerFactory(subsystem: Self.subsystem),
            maxPathsPerBatch: maxPaths, maxInputBytesPerBatch: maxBytes
        )
    }

    func makeBranchService() -> CLIGitBranchService {
        CLIGitBranchService(
            runner: runner, locator: PathExecutableLocator(), environment: environment,
            loggerFactory: LoggerFactory(subsystem: Self.subsystem)
        )
    }

    func makeDiffService(
        maxOutputBytes: Int = GitKitLimits.diffMaxOutputBytes,
        maxLines: Int = GitKitLimits.diffMaxLines
    ) -> CLIGitDiffService {
        CLIGitDiffService(
            runner: runner, locator: PathExecutableLocator(), environment: environment,
            loggerFactory: LoggerFactory(subsystem: Self.subsystem), maxOutputBytes: maxOutputBytes, maxLines: maxLines
        )
    }

    /// Temporary index folders go to `snapshotTemporaryBase`, so tests can check that none is left behind.
    func makeSnapshotService(limits: GitSnapshotLimits = .standard) -> CLIGitSnapshotService {
        CLIGitSnapshotService(
            runner: runner, locator: PathExecutableLocator(), environment: environment,
            loggerFactory: LoggerFactory(subsystem: Self.subsystem), limits: limits,
            temporaryBase: snapshotTemporaryBase
        )
    }

    var snapshotTemporaryBase: URL {
        directory.appendingPathComponent("snapshot-temp", isDirectory: true)
    }

    func makeWorktreeService() -> CLIGitWorktreeService {
        CLIGitWorktreeService(
            runner: runner, locator: PathExecutableLocator(), environment: environment,
            loggerFactory: LoggerFactory(subsystem: Self.subsystem)
        )
    }

    func makeIndexService() -> CLIGitIndexService {
        CLIGitIndexService(
            runner: runner, locator: PathExecutableLocator(), environment: environment,
            loggerFactory: LoggerFactory(subsystem: Self.subsystem)
        )
    }

    func makeHunkService() -> CLIGitHunkService {
        CLIGitHunkService(
            runner: runner, locator: PathExecutableLocator(), environment: environment,
            loggerFactory: LoggerFactory(subsystem: Self.subsystem)
        )
    }

    func makeCommitService() -> CLIGitCommitService {
        CLIGitCommitService(
            runner: runner, locator: PathExecutableLocator(), environment: environment,
            loggerFactory: LoggerFactory(subsystem: Self.subsystem)
        )
    }

    /// A commit service whose environment names no identity, except the variables in `keeping`: only the repository's
    /// config can give one.
    func makeCommitServiceWithoutIdentity(keeping: Set<String> = []) -> CLIGitCommitService {
        let removed = Set(["GIT_AUTHOR_NAME", "GIT_AUTHOR_EMAIL", "GIT_COMMITTER_NAME", "GIT_COMMITTER_EMAIL"])
            .subtracting(keeping)
        return CLIGitCommitService(
            runner: runner, locator: PathExecutableLocator(),
            environment: ShellEnvironment(
                shell: nil, variables: environment.variables.filter { !removed.contains($0.key) }, source: .loginShell
            ),
            loggerFactory: LoggerFactory(subsystem: Self.subsystem)
        )
    }

    /// Runs git with the sandbox environment (plus `extraEnvironment`) and requires the given exit code.
    @discardableResult
    func git(
        _ arguments: [String],
        in folder: URL,
        expectExit: Int32 = 0,
        extraEnvironment: [String: String] = [:]
    ) async throws -> ProcessResult {
        let result = try await runner.run(
            executable: git, arguments: arguments,
            environment: environment.variables.merging(extraEnvironment) { _, extra in extra },
            currentDirectory: folder, timeout: Self.setupTimeout
        )
        let stderr = String(decoding: result.standardError, as: UTF8.self)
        try #require(result.status == .exited(expectExit), "git \(arguments.joined(separator: " ")): \(stderr)")
        return result
    }

    /// Runs git with the sandbox environment and returns the result whatever the exit code.
    func gitResult(_ arguments: [String], in folder: URL) async throws -> ProcessResult {
        try await runner.run(
            executable: git, arguments: arguments, environment: environment.variables, currentDirectory: folder,
            timeout: Self.setupTimeout
        )
    }

    /// `git init -b main` in a new folder; with `commit`, also commits `README.md`.
    func makeRepository(_ name: String, commit: Bool = true) async throws -> URL {
        let repository = try makeDirectory(name)
        try await git(["init", "-q", "-b", "main"], in: repository)
        if commit {
            try write("README.md", "readme\n", in: repository)
            try await commitAll("initial", in: repository)
        }
        return repository
    }

    func makeDirectory(_ relativePath: String, in base: URL? = nil) throws -> URL {
        let folder = (base ?? directory).appendingPathComponent(relativePath, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    @discardableResult
    func write(_ relativePath: String, _ contents: String, in folder: URL) throws -> URL {
        let file = folder.appendingPathComponent(relativePath, isDirectory: false)
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try Data(contents.utf8).write(to: file)
        return file
    }

    func commitAll(_ message: String, in repository: URL) async throws {
        try await git(["add", "-A"], in: repository)
        try await git(["commit", "-q", "-m", message], in: repository)
    }

    /// stdout of a successful git command, as text.
    func gitOutput(_ arguments: [String], in folder: URL) async throws -> String {
        try await String(decoding: git(arguments, in: folder).standardOutput, as: UTF8.self)
    }

    func headOid(in repository: URL) async throws -> String {
        let result = try await git(["rev-parse", "HEAD"], in: repository)
        return String(decoding: result.standardOutput, as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func remove() {
        // `try?` is deliberate: cleanup failure must not mask the test result; the OS purges temp dirs.
        try? FileManager.default.removeItem(at: directory)
    }

    /// `realpath(3)`; unlike `URL.resolvingSymlinksInPath()` it keeps the `/private` prefix git reports.
    static func realPath(_ url: URL) throws -> URL {
        let resolved = try #require(realpath(url.path, nil), "realpath failed")
        defer { free(resolved) }
        return URL(fileURLWithPath: String(cString: resolved), isDirectory: url.hasDirectoryPath)
    }
}
