import CoreKit
import Foundation
import GitKit
import Testing

/// Bare repositories and submodules against real git.
struct CLIGitWorktreeServiceRepositoryKindTests {
    @Test func bareRepositoryWithALinkedWorktree() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let source = try await sandbox.makeRepository("source")
        try await sandbox.git(["clone", "-q", "--bare", source.path, "app.git"], in: sandbox.directory)
        let bare = sandbox.directory.appendingPathComponent("app.git", isDirectory: true)
        let service = sandbox.makeWorktreeService()

        let context = try await service.context(for: bare)
        #expect(context.isBare)
        #expect(context.worktrees.count == 1)
        #expect(context.worktrees[0].isBare)
        #expect(context.currentBranch == "main")
        let added = try await service.addWorktree(branch: "work", in: bare)

        #expect(sameFolder(added.path, sandbox.directory.appendingPathComponent("app.git-worktrees/work")))
        #expect(sandbox.exists(added.path.appendingPathComponent("README.md")))
        #expect(try await sandbox.recordedBase(of: "work", in: bare) == "main")
        let fromLinked = try await service.context(for: added.path)
        #expect(fromLinked.isBare)
        #expect(sameFolder(fromLinked.mainWorktree, bare))
        #expect(fromLinked.currentBranch == "work")
        #expect(try await service.baseBranch(of: added.path) == "main")
        #expect(try await service.baseBranch(of: bare) == nil)
        #expect(try await service.removalCheck(of: bare).isMain)
    }

    @Test func submoduleIsRefused() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let library = try await sandbox.makeRepository("library")
        let superproject = try await sandbox.makeRepository("super")
        try await sandbox.git(
            ["-c", "protocol.file.allow=always", "submodule", "-q", "add", library.path, "sub"], in: superproject
        )
        try await sandbox.git(["commit", "-q", "-m", "add submodule"], in: superproject)
        let submodule = superproject.appendingPathComponent("sub", isDirectory: true)
        let service = sandbox.makeWorktreeService()

        #expect(try await service.context(for: submodule).isSubmodule)
        #expect(try await !service.context(for: superproject).isSubmodule)
        await #expect(throws: GitError.worktreeInSubmodule) {
            try await service.addWorktree(branch: "x", in: submodule)
        }
        let branches = try await sandbox.localBranches(in: submodule)
        #expect(branches == ["main"])
    }
}
