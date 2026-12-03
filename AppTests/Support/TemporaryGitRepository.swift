import CoreKit
import Foundation
@testable import Kite
import os
import ProcessKit
import Testing

/// A fresh git repository in its own temporary directory, isolated from the developer's git configuration.
///
/// The environment is the process environment plus overrides that disable the global and system git config;
/// `user.name`/`user.email` are set in the repository itself. `remove()` deletes the directory.
struct TemporaryGitRepository {
    private static let timeout: Duration = .seconds(10)

    /// The canonical folder, as the app's folder validator returns it when the project is opened.
    let root: URL
    /// With `nested`: the folder that holds `root` (and the sibling `<root>-worktrees` folder of G5), removed whole.
    let sandbox: URL?
    let environment: ShellEnvironment
    private let runner: FoundationProcessRunner
    private let git: URL

    /// `nested`: the repository is `<sandbox>/project`, so folders git makes next to it stay in the sandbox.
    init(loggerFactory: LoggerFactory, nested: Bool = false) async throws {
        let temporary = FileManager.default.temporaryDirectory
            .appending(path: "kite-live-\(UUID().uuidString)", directoryHint: .isDirectory)
        let directory = nested ? temporary.appending(path: "project", directoryHint: .isDirectory) : temporary
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        sandbox = nested ? temporary : nil
        root = try await FileManagerFolderValidator().validateDirectory(directory)
        var variables = ProcessInfo.processInfo.environment
        for name in ["GIT_AUTHOR_NAME", "GIT_AUTHOR_EMAIL", "GIT_COMMITTER_NAME", "GIT_COMMITTER_EMAIL"] {
            variables[name] = nil
        }
        variables["GIT_CONFIG_GLOBAL"] = "/dev/null"
        variables["GIT_CONFIG_NOSYSTEM"] = "1"
        environment = ShellEnvironment(shell: nil, variables: variables, source: .loginShell)
        runner = FoundationProcessRunner(logger: loggerFactory.logger(for: .processKit))
        git = try #require(PathExecutableLocator().locate("git", in: environment))
        try await run(["init", "--quiet"])
        try await run(["config", "user.name", "Kite Tests"])
        try await run(["config", "user.email", "tests@kite.invalid"])
    }

    /// Runs git in the repository and requires it to succeed.
    func run(_ arguments: [String]) async throws {
        let result = try await runner.run(
            executable: git, arguments: arguments, environment: environment.variables,
            currentDirectory: root, timeout: Self.timeout
        )
        #expect(
            result.succeeded,
            """
            git \(arguments.first ?? "") failed (\(git.path), status \(result.status)): \
            \(String(decoding: result.standardError, as: UTF8.self))
            """
        )
    }

    /// Runs git in the repository, for a command that may fail (a merge that stops on a conflict).
    func runAllowingFailure(_ arguments: [String]) async throws {
        _ = try await result(arguments)
    }

    /// Whether git exits with 0.
    func succeeds(_ arguments: [String]) async throws -> Bool {
        try await result(arguments).succeeded
    }

    /// What git prints.
    func output(_ arguments: [String]) async throws -> String {
        try await String(decoding: result(arguments).standardOutput, as: UTF8.self)
    }

    private func result(_ arguments: [String]) async throws -> ProcessResult {
        try await runner.run(
            executable: git, arguments: arguments, environment: environment.variables,
            currentDirectory: root, timeout: Self.timeout
        )
    }

    func url(_ relativePath: String) -> URL {
        root.appending(path: relativePath)
    }

    func write(_ relativePath: String, _ text: String = "content\n") throws {
        let file = url(relativePath)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: file)
    }

    func remove() {
        do {
            try FileManager.default.removeItem(at: sandbox ?? root)
        } catch {
            Issue.record("Could not remove temp repository: \(error)")
        }
    }
}
