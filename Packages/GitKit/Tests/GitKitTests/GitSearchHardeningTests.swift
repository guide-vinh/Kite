import CoreKit
import Darwin
import Foundation
@testable import GitKit
import os
import ProcessKit
import Testing

/// Opening or searching a folder must never run a command the folder's own git config names: `core.fsmonitor`
/// (hook), `core.pager`/`pager.grep` (pager), `diff.external` and a `textconv` driver (filters).
struct GitSearchHardeningTests {
    private static let override = ["-c", "core.fsmonitor=false"]

    @Test func searchCommandsStartWithTheOverrideAndNeverAskForTextconv() async throws {
        let runner = FakeProcessRunner(outcomes: [
            .success(FakeGit.result(.exited(1))),
            .success(FakeGit.result(.exited(0))),
        ])
        let grep = GitGrepContentSearcher(
            runner: runner, locator: FakeExecutableLocator(location: FakeGit.executable),
            environment: FakeGit.environment, loggerFactory: FakeGit.loggerFactory
        )
        let lsFiles = GitLsFilesEnumerator(
            runner: runner, locator: FakeExecutableLocator(location: FakeGit.executable),
            environment: FakeGit.environment, loggerFactory: FakeGit.loggerFactory
        )

        _ = try await grep.search(ContentSearchQuery(pattern: "x"), in: FakeGit.root, limit: 10)
        _ = try await lsFiles.entries(under: FakeGit.root, root: FakeGit.root, options: FileIndexOptions())

        let calls = await runner.calls
        #expect(calls.map { Array($0.arguments.prefix(3)) } == [
            Self.override + ["grep"], Self.override + ["ls-files"],
        ])
        #expect(calls.allSatisfy { !$0.arguments.contains("--textconv") })
        #expect(calls.first?.arguments.contains("--no-textconv") == true)
        #expect(calls.allSatisfy { $0.environment["GIT_OPTIONAL_LOCKS"] == "0" })
        #expect(calls.allSatisfy { $0.environment["GIT_TERMINAL_PROMPT"] == "0" && $0.environment["LC_ALL"] == "C" })
    }

    @Test func repositoryConfiguredCommandsDoNotRunDuringSearchOrListing() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("hostile")
        let marker = sandbox.directory.appendingPathComponent("command-ran")
        let script = try sandbox.write(
            "mark.sh",
            "#!/bin/sh\ntouch '\(marker.path)'\ncat \"$1\" 2>/dev/null\n",
            in: sandbox.directory
        )
        try #require(chmod(script.path, 0o755) == 0)
        try sandbox.write(".gitattributes", "* diff=mark\n", in: repository)
        try sandbox.write("a.txt", "foo\n", in: repository)
        try await sandbox.commitAll("files", in: repository)
        for (key, value) in [
            ("core.fsmonitor", script.path), ("core.pager", script.path), ("pager.grep", "true"),
            ("diff.external", script.path), ("diff.mark.textconv", script.path),
        ] {
            try await sandbox.git(["config", key, value], in: repository)
        }
        // Control: the textconv driver does run when git is asked for it.
        try await sandbox.git(["grep", "--textconv", "-e", "foo"], in: repository)
        try #require(FileManager.default.fileExists(atPath: marker.path), "the textconv driver must run when asked")
        try FileManager.default.removeItem(at: marker)

        let runner = FoundationProcessRunner(logger: Logger(subsystem: GitTestSandbox.subsystem, category: "test"))
        let factory = LoggerFactory(subsystem: GitTestSandbox.subsystem)
        let grep = GitGrepContentSearcher(
            runner: runner, locator: PathExecutableLocator(), environment: sandbox.environment, loggerFactory: factory
        )
        let lsFiles = GitLsFilesEnumerator(
            runner: runner, locator: PathExecutableLocator(), environment: sandbox.environment, loggerFactory: factory
        )
        let result = try await grep.search(ContentSearchQuery(pattern: "foo"), in: repository, limit: 10)
        let entries = try await lsFiles.entries(under: repository, root: repository, options: FileIndexOptions())

        #expect(result.matches.map(\.relativePath) == ["a.txt"])
        #expect(entries.contains(IndexedEntry(relativePath: "a.txt", isDirectory: false)))
        #expect(!FileManager.default.fileExists(atPath: marker.path), "a repository-configured command ran")
    }
}
