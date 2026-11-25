import CoreKit
import Foundation
import GitKit
import Testing

/// `baseTree(of:)` against real git in temp repositories (G5-C, "Against <base>"): the merge base with commits on both
/// sides, a recorded base that was deleted, a detached worktree, the main worktree, and unrelated histories.
struct CLIGitWorktreeServiceBaseTreeTests {
    private func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func tree(of commit: String, in folder: URL, _ sandbox: GitTestSandbox) async throws -> String {
        try await trimmed(sandbox.gitOutput(["rev-parse", "\(commit)^{tree}"], in: folder))
    }

    @Test func theMergeBaseWithCommitsOnBothSides() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("app")
        let fork = try await sandbox.headOid(in: repository)
        let service = sandbox.makeWorktreeService()
        let worktree = try await service.addWorktree(branch: "work", in: repository)
        try sandbox.write("feature.txt", "work\n", in: worktree.path)
        try await sandbox.commitAll("work", in: worktree.path)
        try sandbox.write("main.txt", "main moved on\n", in: repository)
        try await sandbox.commitAll("main", in: repository)

        let base = try #require(try await service.baseTree(of: worktree.path))
        #expect(base.branch == "main")
        #expect(base.mergeBase.hex == fork, "the fork point, not main's tip or the worktree's HEAD")
        #expect(try await base.tree.hex == tree(of: fork, in: repository, sandbox))
    }

    @Test func aDeletedBaseWithNoFallbackIsNil() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("app")
        try await sandbox.git(["switch", "-q", "-c", "dev"], in: repository)
        let service = sandbox.makeWorktreeService()
        let worktree = try await service.addWorktree(branch: "work", in: repository)
        #expect(try await service.baseTree(of: worktree.path)?.branch == "dev")
        // The main worktree leaves dev detached, dev is deleted: no record, no branch to fall back on.
        try await sandbox.git(["switch", "-q", "--detach"], in: repository)
        try await sandbox.git(["branch", "-q", "-D", "dev"], in: repository)

        #expect(try await service.baseTree(of: worktree.path) == nil)
    }

    @Test func aDeletedBaseFallsBackToTheMainWorktreesBranch() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("app")
        try await sandbox.git(["switch", "-q", "-c", "dev"], in: repository)
        let service = sandbox.makeWorktreeService()
        let worktree = try await service.addWorktree(branch: "work", in: repository)
        try await sandbox.git(["switch", "-q", "main"], in: repository)
        try await sandbox.git(["branch", "-q", "-D", "dev"], in: repository)

        #expect(try await service.baseTree(of: worktree.path)?.branch == "main")
    }

    @Test func aDetachedWorktreeIsComparedWithTheMainWorktreesBranch() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("app")
        let fork = try await sandbox.headOid(in: repository)
        let service = sandbox.makeWorktreeService()
        let worktree = try await service.addWorktree(branch: "work", in: repository)
        try sandbox.write("feature.txt", "work\n", in: worktree.path)
        try await sandbox.commitAll("work", in: worktree.path)
        try await sandbox.git(["switch", "-q", "--detach"], in: worktree.path)

        let base = try #require(try await service.baseTree(of: worktree.path))
        #expect(base.branch == "main")
        #expect(base.mergeBase.hex == fork)
    }

    @Test func theMainWorktreeHasNoBase() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("app")
        let service = sandbox.makeWorktreeService()
        _ = try await service.addWorktree(branch: "work", in: repository)

        #expect(try await service.baseTree(of: repository) == nil)
    }

    @Test func unrelatedHistoriesHaveNoBase() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("app")
        let service = sandbox.makeWorktreeService()
        let worktree = try await service.addWorktree(branch: "work", in: repository)
        // work's history is replaced by a root commit that main does not share.
        try await sandbox.git(["checkout", "-q", "--orphan", "lonely"], in: worktree.path)
        try await sandbox.commitAll("root", in: worktree.path)
        try await sandbox.git(["branch", "-q", "-M", "work"], in: worktree.path)

        #expect(try await service.baseTree(of: worktree.path) == nil)
    }
}
