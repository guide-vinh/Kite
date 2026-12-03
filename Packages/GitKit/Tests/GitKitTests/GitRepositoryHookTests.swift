import CoreKit
import Darwin
import Foundation
@testable import GitKit
import Testing

/// SECFIX 2 (F1): a repository's hooks — in `.git/hooks` or under a `core.hooksPath` the repository sets — must not
/// run for the git commands Kite runs on its own (status, diff, the session snapshot's `git add`, branch list, ignore
/// checks). Commands the user starts (commit) still run them, as git in a terminal would. Real git, temp repositories;
/// each test first shows with plain git that the hook does run, so a passing test is not vacuous.
struct GitRepositoryHookTests {
    /// Hooks git runs while writing the index or a ref, or around a commit.
    static let hookNames = [
        "post-index-change", "reference-transaction", "post-checkout", "pre-commit", "post-commit", "pre-auto-gc",
    ]

    /// A repository with a hook script for every name in `hookNames`; each writes `<marker folder>/<hook name>`.
    private struct Fixture {
        let sandbox: GitTestSandbox
        let repository: URL
        let markers: URL

        init(_ sandbox: GitTestSandbox, repositorySetHooksPath: Bool) async throws {
            self.sandbox = sandbox
            repository = try await sandbox.makeRepository("hooks")
            markers = try sandbox.makeDirectory("markers")
            let hooks = repositorySetHooksPath
                ? try sandbox.makeDirectory("custom-hooks", in: repository)
                : repository.appendingPathComponent(".git/hooks", isDirectory: true)
            for name in GitRepositoryHookTests.hookNames {
                let marker = markers.appendingPathComponent(name)
                let hook = try sandbox.write(name, "#!/bin/sh\ntouch '\(marker.path)'\nexit 0\n", in: hooks)
                try #require(chmod(hook.path, 0o755) == 0)
            }
            if repositorySetHooksPath {
                try await sandbox.git(["config", "core.hooksPath", "custom-hooks"], in: repository)
            }
        }

        var ran: [String] {
            ((try? FileManager.default.contentsOfDirectory(atPath: markers.path)) ?? []).sorted()
        }

        func clearMarkers() throws {
            for name in ran {
                try FileManager.default.removeItem(at: markers.appendingPathComponent(name))
            }
        }

        /// Plain `git add` runs `post-index-change`.
        func requireControlRuns() async throws {
            try sandbox.write("control.txt", "control\n", in: repository)
            try await sandbox.git(["add", "control.txt"], in: repository)
            try #require(ran.contains("post-index-change"), "the setup must run the hook under plain git")
            try await sandbox.git(["rm", "-q", "--cached", "control.txt"], in: repository)
            try FileManager.default.removeItem(at: repository.appendingPathComponent("control.txt"))
            try clearMarkers()
        }
    }

    @Test(arguments: [false, true])
    func snapshotDoesNotRunRepositoryHooks(repositorySetHooksPath: Bool) async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let fixture = try await Fixture(sandbox, repositorySetHooksPath: repositorySetHooksPath)
        try await fixture.requireControlRuns()
        try sandbox.write("README.md", "changed\n", in: fixture.repository)
        try sandbox.write("new file.txt", "new\n", in: fixture.repository)
        let service = sandbox.makeSnapshotService()

        let baseline = try await service.snapshot(of: fixture.repository)
        try sandbox.write("later.txt", "later\n", in: fixture.repository)
        let changes = try await service.changes(since: baseline.tree, in: fixture.repository)

        #expect(changes.changes.map(\.path) == [GitRepositoryPath("later.txt")])
        #expect(fixture.ran.isEmpty, "Kite's snapshot ran hooks: \(fixture.ran)")
    }

    @Test func backgroundReadsDoNotRunRepositoryHooks() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let fixture = try await Fixture(sandbox, repositorySetHooksPath: true)
        try await fixture.requireControlRuns()
        try sandbox.write("README.md", "changed\n", in: fixture.repository)
        let readme = fixture.repository.appendingPathComponent("README.md")

        _ = try await sandbox.makeService().status(at: fixture.repository)
        _ = try await sandbox.makeDiffService().diff(
            GitDiffRequest(path: GitRepositoryPath("README.md"), source: .unstaged), in: fixture.repository
        )
        _ = try await sandbox.makeBranchService().branches(in: fixture.repository)
        _ = try await sandbox.makeIgnoreChecker().ignoredPaths([readme], repositoryRoot: fixture.repository)
        _ = try await sandbox.makeCommitService().lastCommit(in: fixture.repository)

        #expect(fixture.ran.isEmpty, "Kite's background git ran hooks: \(fixture.ran)")
    }

    /// The user's own commit keeps the repository's hooks, as git in a terminal would.
    @Test func userCommitStillRunsRepositoryHooks() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let fixture = try await Fixture(sandbox, repositorySetHooksPath: true)
        try sandbox.write("README.md", "changed\n", in: fixture.repository)
        try await sandbox.makeIndexService().stage([GitRepositoryPath("README.md")], in: fixture.repository)
        #expect(fixture.ran.contains("post-index-change"))

        _ = try await sandbox.makeCommitService().commit(message: "user", amend: false, in: fixture.repository)

        #expect(fixture.ran.contains("pre-commit"))
        #expect(fixture.ran.contains("post-commit"))
    }

    @Test func onlyUserStartedCommandsOmitTheHooksOverride() {
        let automatic = GitCommandRunner.arguments("add", ["-u"], literalPathspecs: true)
        let user = GitCommandRunner.arguments("commit", ["-F", "-"], literalPathspecs: false, runsRepositoryHooks: true)

        #expect(automatic == ["-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null", "--literal-pathspecs",
                              "add", "-u"])
        #expect(user == ["-c", "core.fsmonitor=false", "commit", "-F", "-"])
    }
}
