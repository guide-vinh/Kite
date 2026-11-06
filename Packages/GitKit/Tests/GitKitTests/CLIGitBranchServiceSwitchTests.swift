import CoreKit
import Foundation
import GitKit
import Testing

/// `switchBranch` and `stashAndSwitch` against real git.
struct CLIGitBranchServiceSwitchTests {
    /// `main`: shared.txt, a.txt = "main". `other`: shared.txt, a.txt = "other", new.txt. HEAD on `main`.
    private func makeTwoBranches(_ sandbox: GitTestSandbox) async throws -> URL {
        let repository = try await sandbox.makeRepository("switch")
        try sandbox.write("shared.txt", "same\n", in: repository)
        try sandbox.write("a.txt", "main\n", in: repository)
        try await sandbox.commitAll("main files", in: repository)
        try await sandbox.git(["switch", "-q", "-c", "other"], in: repository)
        try sandbox.write("a.txt", "other\n", in: repository)
        try sandbox.write("new.txt", "only on other\n", in: repository)
        try await sandbox.commitAll("other files", in: repository)
        try await sandbox.git(["switch", "-q", "main"], in: repository)
        return repository
    }

    private func currentBranch(_ sandbox: GitTestSandbox, _ repository: URL) async throws -> String {
        try await sandbox.gitOutput(["symbolic-ref", "--short", "HEAD"], in: repository)
            .trimmingCharacters(in: .newlines)
    }

    private func read(_ name: String, in repository: URL) throws -> String {
        try String(contentsOf: repository.appendingPathComponent(name), encoding: .utf8)
    }

    @Test func switchCarriesChangeToFileIdenticalOnBothBranches() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeTwoBranches(sandbox)
        try sandbox.write("shared.txt", "edited\n", in: repository)

        try await sandbox.makeBranchService().switchBranch(to: "other", in: repository)

        #expect(try await currentBranch(sandbox, repository) == "other")
        #expect(try read("shared.txt", in: repository) == "edited\n")
        #expect(try read("a.txt", in: repository) == "other\n")
    }

    @Test func refusedSwitchReportsExactConflictsAndLeavesWorktree() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeTwoBranches(sandbox)
        try sandbox.write("a.txt", "local edit\n", in: repository)
        try sandbox.write("new.txt", "untracked here\n", in: repository)
        try sandbox.write("unrelated.txt", "untracked, not on other\n", in: repository)
        try sandbox.write("shared.txt", "carried\n", in: repository)

        await #expect(throws: GitError.wouldOverwrite(files: ["a.txt", "new.txt"])) {
            try await sandbox.makeBranchService().switchBranch(to: "other", in: repository)
        }

        #expect(try await currentBranch(sandbox, repository) == "main")
        #expect(try read("a.txt", in: repository) == "local edit\n")
        #expect(try read("new.txt", in: repository) == "untracked here\n")
        #expect(try read("shared.txt", in: repository) == "carried\n")
    }

    @Test func missingBranchIsNotFound() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeTwoBranches(sandbox)
        try await sandbox.git(["tag", "a-tag"], in: repository)

        await #expect(throws: GitError.branchNotFound(name: "nope")) {
            try await sandbox.makeBranchService().switchBranch(to: "nope", in: repository)
        }
        // A tag is not a local branch: `--no-guess` and the `refs/heads/` check never fall back to other refs.
        await #expect(throws: GitError.branchNotFound(name: "a-tag")) {
            try await sandbox.makeBranchService().switchBranch(to: "a-tag", in: repository)
        }
        #expect(try await currentBranch(sandbox, repository) == "main")
    }

    @Test func mergeInProgressBlocksSwitchAndStashSwitch() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeTwoBranches(sandbox)
        try sandbox.write("a.txt", "main again\n", in: repository)
        try await sandbox.commitAll("diverge", in: repository)
        try await sandbox.git(["merge", "-q", "other"], in: repository, expectExit: 1)
        let service = sandbox.makeBranchService()

        await #expect(throws: GitError.inProgressOperation(.merging)) {
            try await service.switchBranch(to: "other", in: repository)
        }
        await #expect(throws: GitError.inProgressOperation(.merging)) {
            _ = try await service.stashAndSwitch(to: "other", in: repository)
        }
        await #expect(throws: GitError.inProgressOperation(.merging)) {
            try await service.createBranch(named: "fresh", switchToIt: true, in: repository)
        }
        #expect(try await sandbox.makeService().status(at: repository).operation == .merging)
    }

    @Test func stashAndSwitchStashesUntrackedFiles() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeTwoBranches(sandbox)
        try sandbox.write("a.txt", "local edit\n", in: repository)
        try sandbox.write("new.txt", "untracked here\n", in: repository)

        let outcome = try await sandbox.makeBranchService().stashAndSwitch(to: "other", in: repository)

        #expect(outcome == GitStashSwitchOutcome(didStash: true))
        #expect(try await currentBranch(sandbox, repository) == "other")
        #expect(try read("new.txt", in: repository) == "only on other\n")
        #expect(try read("a.txt", in: repository) == "other\n")
        let stashList = try await sandbox.gitOutput(["stash", "list", "--format=%s"], in: repository)
        #expect(stashList == "On main: kite: switch to other\n")
        let untrackedInStash = try await sandbox.gitOutput(["show", "stash@{0}^3:new.txt"], in: repository)
        #expect(untrackedInStash == "untracked here\n")
        #expect(try await sandbox.makeService().status(at: repository).status.changes.isEmpty)
    }

    @Test func stashAndSwitchWithoutChangesDoesNotStash() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeTwoBranches(sandbox)

        let outcome = try await sandbox.makeBranchService().stashAndSwitch(to: "other", in: repository)

        #expect(outcome == GitStashSwitchOutcome(didStash: false))
        #expect(try await currentBranch(sandbox, repository) == "other")
        #expect(try await sandbox.gitOutput(["stash", "list"], in: repository).isEmpty)
    }

    @Test func stashAndSwitchChecksTheBranchBeforeStashing() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeTwoBranches(sandbox)
        try sandbox.write("a.txt", "local edit\n", in: repository)

        await #expect(throws: GitError.branchNotFound(name: "missing")) {
            _ = try await sandbox.makeBranchService().stashAndSwitch(to: "missing", in: repository)
        }
        #expect(try await sandbox.gitOutput(["stash", "list"], in: repository).isEmpty)
        #expect(try read("a.txt", in: repository) == "local edit\n")
    }

    /// A `post-checkout` hook's exit status becomes `git switch`'s; a failing one makes the switch "fail" with no
    /// conflicting files (documented approximation: the branch did change).
    private func installFailingPostCheckoutHook(in repository: URL) throws {
        let hook = repository.appendingPathComponent(".git/hooks/post-checkout")
        try FileManager.default.createDirectory(at: hook.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("#!/bin/sh\nexit 1\n".utf8).write(to: hook)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: hook.path)
    }

    @Test func failingSwitchAfterStashIsReported() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeTwoBranches(sandbox)
        try sandbox.write("a.txt", "local edit\n", in: repository)
        try installFailingPostCheckoutHook(in: repository)

        await #expect(throws: GitError.switchFailedAfterStash) {
            _ = try await sandbox.makeBranchService().stashAndSwitch(to: "other", in: repository)
        }
        #expect(try await sandbox.gitOutput(["stash", "list", "--format=%s"], in: repository)
            == "On main: kite: switch to other\n")
    }

    /// The output of a failed switch, or `nil` (with an issue) for any other outcome.
    private func switchFailureOutput(_ work: () async throws(GitError) -> Void) async -> String? {
        do throws(GitError) {
            try await work()
            Issue.record("expected switchFailed")
        } catch {
            if case let .switchFailed(output) = error {
                return output
            }
            Issue.record("expected switchFailed, got \(error)")
        }
        return nil
    }

    @Test func switchFailureWithoutConflictsCarriesGitsOutput() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeTwoBranches(sandbox)
        try installFailingPostCheckoutHook(in: repository)
        let service = sandbox.makeBranchService()

        let output = await switchFailureOutput { () throws(GitError) in
            try await service.switchBranch(to: "other", in: repository)
        }

        #expect(output != nil)
    }

    @Test func lockedIndexFailsTheSwitchWithGitsOutputAndChangesNothing() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeTwoBranches(sandbox)
        let lock = repository.appending(path: ".git/index.lock")
        try Data().write(to: lock)
        let service = sandbox.makeBranchService()

        let output = await switchFailureOutput { () throws(GitError) in
            try await service.switchBranch(to: "other", in: repository)
        }

        #expect(output?.contains("index.lock") == true)
        try FileManager.default.removeItem(at: lock)
        #expect(try await currentBranch(sandbox, repository) == "main")
    }

    @Test func lockedRefFailsCreateAndSwitchWithGitsOutput() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeTwoBranches(sandbox)
        try Data().write(to: repository.appending(path: ".git/refs/heads/fresh.lock"))
        let service = sandbox.makeBranchService()

        let output = await switchFailureOutput { () throws(GitError) in
            try await service.createBranch(named: "fresh", switchToIt: true, in: repository)
        }

        #expect(output?.contains("fresh.lock") == true)
    }
}
