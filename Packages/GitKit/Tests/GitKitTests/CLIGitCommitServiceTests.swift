import CoreKit
import Foundation
import GitKit
import Testing

/// `CLIGitCommitService` against real git.
struct CLIGitCommitServiceTests {
    private func commitCount(_ sandbox: GitTestSandbox, _ repository: URL) async throws -> String {
        try await sandbox.gitOutput(["rev-list", "--count", "HEAD"], in: repository)
    }

    private func lastMessage(_ sandbox: GitTestSandbox, _ repository: URL) async throws -> String {
        try await sandbox.gitOutput(["log", "-1", "--format=%B"], in: repository)
    }

    @Test func commitReturnsHeadAndKeepsTheExactMessage() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("commit")
        try sandbox.write("a.txt", "a\n", in: repository)
        try await sandbox.git(["add", "a.txt"], in: repository)
        let message = "Sửa lỗi: thêm tệp ü\n\nDòng thứ hai.\n- gạch đầu dòng"

        let result = try await sandbox.makeCommitService().commit(message: message, amend: false, in: repository)

        #expect(try await result.oid == (sandbox.headOid(in: repository)))
        #expect(result.oid.count == 40)
        #expect(try await lastMessage(sandbox, repository) == message + "\n\n")
        #expect(try await commitCount(sandbox, repository) == "2\n")
    }

    @Test func emptyMessageRunsNothing() async throws {
        let runner = FakeProcessRunner(outcomes: [])
        for message in ["", "  \n\t \n"] {
            await #expect(throws: GitError.emptyCommitMessage) {
                _ = try await FakeGit.commitService(runner).commit(message: message, amend: false, in: FakeGit.root)
            }
        }
        #expect(await runner.calls.isEmpty)
    }

    @Test func nothingStagedIsNothingToCommit() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("commit")
        try sandbox.write("README.md", "unstaged edit\n", in: repository)

        await #expect(throws: GitError.nothingToCommit) {
            _ = try await sandbox.makeCommitService().commit(message: "x", amend: false, in: repository)
        }
        #expect(try await commitCount(sandbox, repository) == "1\n")
    }

    @Test func rejectingCommitMsgHookIsCommitFailedWithItsOutput() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("commit")
        let hook = repository.appendingPathComponent(".git/hooks/commit-msg")
        try FileManager.default.createDirectory(at: hook.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("#!/bin/sh\necho KITE-HOOK-MARKER\nexit 1\n".utf8).write(to: hook)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: hook.path)
        try sandbox.write("a.txt", "a\n", in: repository)
        try await sandbox.git(["add", "a.txt"], in: repository)

        do {
            _ = try await sandbox.makeCommitService().commit(message: "blocked", amend: false, in: repository)
            Issue.record("expected commitFailed")
        } catch {
            guard case let .commitFailed(output) = error else {
                Issue.record("expected commitFailed, got \(error)")
                return
            }
            #expect(output.contains("KITE-HOOK-MARKER"))
        }
        #expect(try await commitCount(sandbox, repository) == "1\n")
    }

    @Test func amendChangesTheMessageAndKeepsOneCommit() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("commit")
        let before = try await sandbox.headOid(in: repository)

        let result = try await sandbox.makeCommitService().commit(message: "reworded", amend: true, in: repository)

        #expect(result.oid != before)
        #expect(try await result.oid == (sandbox.headOid(in: repository)))
        #expect(try await commitCount(sandbox, repository) == "1\n")
        #expect(try await lastMessage(sandbox, repository) == "reworded\n\n")
    }

    @Test func amendOnUnbornBranchNeedsCommits() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("unborn", commit: false)

        await #expect(throws: GitError.noCommits) {
            _ = try await sandbox.makeCommitService().commit(message: "x", amend: true, in: repository)
        }
    }

    @Test func firstCommitOnUnbornBranch() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("unborn", commit: false)
        let service = sandbox.makeCommitService()
        await #expect(throws: GitError.nothingToCommit) {
            _ = try await service.commit(message: "empty index", amend: false, in: repository)
        }
        try sandbox.write("first.txt", "1\n", in: repository)
        try await sandbox.git(["add", "first.txt"], in: repository)

        let result = try await service.commit(message: "first", amend: false, in: repository)

        #expect(try await result.oid == (sandbox.headOid(in: repository)))
        #expect(try await commitCount(sandbox, repository) == "1\n")
    }

    @Test func mergeCommitIsAllowedWithoutNewStagedChanges() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("merge")
        try await sandbox.git(["switch", "-q", "-c", "side"], in: repository)
        try await sandbox.git(["commit", "-q", "--allow-empty", "-m", "side"], in: repository)
        try await sandbox.git(["switch", "-q", "main"], in: repository)
        try await sandbox.git(["commit", "-q", "--allow-empty", "-m", "main"], in: repository)
        try await sandbox.git(["merge", "-q", "--no-ff", "--no-commit", "side"], in: repository)

        let result = try await sandbox.makeCommitService().commit(message: "Merge side", amend: false, in: repository)

        let parents = try await sandbox.gitOutput(["rev-list", "--parents", "-n", "1", result.oid], in: repository)
        #expect(parents.split(separator: " ").count == 3)
        #expect(try await sandbox.makeService().status(at: repository).operation == .none)
    }
}
