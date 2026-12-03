import CoreKit
import Darwin
import Foundation
@testable import GitKit
import Testing

/// A repository's `core.fsmonitor` names a command git runs as a hook during `status`. Opening a folder must never
/// run a command the folder itself configures, so every git call overrides it with `-c core.fsmonitor=false`.
struct GitFSMonitorTests {
    private static let override = ["-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null"]

    @Test func everyGitCallStartsWithTheOverride() async throws {
        let runner = FakeProcessRunner(outcomes: [FakeGit.probeSuccess] + FakeGit.noFilterOverrides + [
            .success(FakeGit.result(.exited(0))),
            .success(FakeGit.result(.exited(0))),
        ])

        _ = try await FakeGit.service(runner).status(at: FakeGit.root)
        _ = try await FakeGit.checker(runner).ignoredPaths(
            [FakeGit.root.appendingPathComponent("a.log")], repositoryRoot: FakeGit.root
        )

        let calls = await runner.calls
        #expect(calls.count == 5)
        #expect(calls.allSatisfy { Array($0.arguments.prefix(Self.override.count)) == Self.override })
        #expect(calls.map { $0.arguments.dropFirst(Self.override.count).first } == [
            "rev-parse", "config", "ls-files", "status", "check-ignore",
        ])
    }

    @Test func repositoryConfiguredHookDoesNotRunDuringStatus() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("fsmonitor")
        let marker = sandbox.directory.appendingPathComponent("hook-ran")
        let hook = try sandbox.write("hook.sh", "#!/bin/sh\ntouch '\(marker.path)'\n", in: sandbox.directory)
        try #require(chmod(hook.path, 0o755) == 0)
        try await sandbox.git(["config", "core.fsmonitor", hook.path], in: repository)
        // Control: plain `git status` does run the repository's hook.
        try await sandbox.git(["status", "--porcelain"], in: repository)
        try #require(FileManager.default.fileExists(atPath: marker.path), "the hook must run without the override")
        try FileManager.default.removeItem(at: marker)

        let result = try await sandbox.makeService().status(at: repository)

        #expect(result.status.changes.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: marker.path), "Kite's status ran the repository's hook")
    }
}
