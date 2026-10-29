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
    let environment: ShellEnvironment
    private let runner: FoundationProcessRunner
    private let git: URL

    init(loggerFactory: LoggerFactory) async throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "kite-live-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        root = try await FileManagerFolderValidator().validateDirectory(directory)
        var variables = ProcessInfo.processInfo.environment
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
        #expect(result.succeeded, "git \(arguments.first ?? "") failed")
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
            try FileManager.default.removeItem(at: root)
        } catch {
            Issue.record("Could not remove temp repository: \(error)")
        }
    }
}
