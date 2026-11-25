import CoreKit
import Foundation
import GitKit
import Testing

/// `baseBranch`, `removalCheck` and `removeWorktree` against real git in temp repositories.
struct CLIGitWorktreeServiceRemovalTests {
    /// A repository `app` with a Kite worktree on branch `work`, started from `main`.
    private func setUp(_ sandbox: GitTestSandbox) async throws -> (repository: URL, worktree: GitWorktree) {
        let repository = try await sandbox.makeRepository("app")
        try sandbox.write(".gitignore", "*.log\n", in: repository)
        try await sandbox.commitAll("ignore logs", in: repository)
        let worktree = try await sandbox.makeWorktreeService().addWorktree(branch: "work", in: repository)
        return (repository, worktree)
    }

    @Test func cleanAndMergedIsRemovedAndTheBranchIsKept() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let (repository, worktree) = try await setUp(sandbox)
        try sandbox.write("build.log", "ignored\n", in: worktree.path)
        let service = sandbox.makeWorktreeService()

        let check = try await service.removalCheck(of: worktree.path)
        #expect(check.canRemoveWithoutForce)
        #expect(check.base == "main")
        #expect(check.changedFiles.isEmpty, "ignored files are not listed")
        #expect(check.requiredConsent == .clean)
        try await service.removeWorktree(at: worktree.path, consent: .clean)

        #expect(!sandbox.exists(worktree.path))
        #expect(try await sandbox.localBranches(in: repository) == ["main", "work"])
        #expect(try await service.context(for: repository).worktrees.count == 1)
    }

    @Test func dirtyIsRefusedUntilChangesAreDiscarded() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let (repository, worktree) = try await setUp(sandbox)
        try sandbox.write("README.md", "edited\n", in: worktree.path)
        try sandbox.write("new file ü.txt", "new\n", in: worktree.path)
        let service = sandbox.makeWorktreeService()

        let check = try await service.removalCheck(of: worktree.path)
        #expect(check.changedFiles == [GitRepositoryPath("README.md"), GitRepositoryPath("new file ü.txt")])
        #expect(check.refusalReasons == [.uncommittedChanges(fileCount: 2)])
        #expect(check.requiredConsent == .discardingChanges)
        for consent in [GitWorktreeRemovalConsent.clean, .keepingUnmergedCommits] {
            await #expect(throws: GitError.worktreeNotRemovable(changedFileCount: 2, unmergedCommitCount: 0)) {
                try await service.removeWorktree(at: worktree.path, consent: consent)
            }
            #expect(sandbox.exists(worktree.path.appendingPathComponent("new file ü.txt")), "\(consent)")
        }

        try await service.removeWorktree(at: worktree.path, consent: .discardingChanges)
        #expect(!sandbox.exists(worktree.path))
        #expect(try await sandbox.localBranches(in: repository) == ["main", "work"])
    }

    @Test func unmergedCommitsAreCountedAndKeptOnTheBranch() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let (repository, worktree) = try await setUp(sandbox)
        try sandbox.write("feature.txt", "work\n", in: worktree.path)
        try await sandbox.commitAll("one", in: worktree.path)
        try sandbox.write("feature.txt", "more work\n", in: worktree.path)
        try await sandbox.commitAll("two", in: worktree.path)
        let tip = try await sandbox.headOid(in: worktree.path)
        let service = sandbox.makeWorktreeService()

        let check = try await service.removalCheck(of: worktree.path)
        #expect(check.unmergedCommitCount == 2)
        #expect(check.refusalReasons == [.unmergedCommits(count: 2)])
        #expect(check.requiredConsent == .keepingUnmergedCommits)
        for consent in [GitWorktreeRemovalConsent.clean, .discardingChanges] {
            await #expect(throws: GitError.worktreeNotRemovable(changedFileCount: 0, unmergedCommitCount: 2)) {
                try await service.removeWorktree(at: worktree.path, consent: consent)
            }
            #expect(sandbox.exists(worktree.path), "\(consent)")
        }

        try await service.removeWorktree(at: worktree.path, consent: .keepingUnmergedCommits)
        #expect(!sandbox.exists(worktree.path))
        #expect(try await sandbox.gitOutput(["rev-parse", "refs/heads/work"], in: repository) == tip + "\n")
    }

    @Test func lockedIsRefusedEvenWhenDiscarding() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let (repository, worktree) = try await setUp(sandbox)
        try await sandbox.git(["worktree", "lock", "--reason", "on a USB disk", worktree.path.path], in: repository)
        let service = sandbox.makeWorktreeService()

        let check = try await service.removalCheck(of: worktree.path)
        #expect(check.isLocked)
        #expect(check.lockReason == "on a USB disk")
        #expect(!check.canRemoveDiscardingChanges)
        await #expect(throws: GitError.worktreeLocked(reason: "on a USB disk")) {
            try await service.removeWorktree(at: worktree.path, consent: .discardingChanges)
        }
        #expect(sandbox.exists(worktree.path.appendingPathComponent("README.md")))
    }

    @Test func mainIsRefused() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let (repository, _) = try await setUp(sandbox)
        let service = sandbox.makeWorktreeService()

        let check = try await service.removalCheck(of: repository)
        #expect(check.isMain)
        #expect(check.refusalReasons == [.mainWorktree])
        await #expect(throws: GitError.cannotRemoveMainWorktree) {
            try await service.removeWorktree(at: repository, consent: .discardingChanges)
        }
        #expect(sandbox.exists(repository.appendingPathComponent("README.md")))
    }

    @Test func baseFallsBackToTheMainBranchWhenTheRecordedOneIsGone() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("app")
        try await sandbox.git(["branch", "start"], in: repository)
        try await sandbox.git(["switch", "-q", "start"], in: repository)
        let service = sandbox.makeWorktreeService()
        let worktree = try await service.addWorktree(branch: "work", in: repository)
        #expect(try await service.baseBranch(of: worktree.path) == "start")

        try await sandbox.git(["switch", "-q", "main"], in: repository)
        try await sandbox.git(["branch", "-q", "-D", "start"], in: repository)

        #expect(try await service.baseBranch(of: worktree.path) == "main")
        #expect(try await service.baseBranch(of: repository) == nil)
        let inside = try sandbox.makeDirectory("sub", in: worktree.path)
        #expect(try await service.baseBranch(of: inside) == "main")
    }

    @Test func plainFolderAndOtherRepository() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let (_, worktree) = try await setUp(sandbox)
        let other = try await sandbox.makeRepository("other")

        await #expect(throws: GitError.notARepository) {
            try await sandbox.makeWorktreeService().removalCheck(of: sandbox.makeDirectory("plain"))
        }
        #expect(try await sandbox.makeWorktreeService().removalCheck(of: other).isMain)
        #expect(sandbox.exists(worktree.path))
    }
}
