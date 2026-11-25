import CoreKit
import Foundation
import GitKit
import Testing

/// `CLIGitWorktreeService.context` and `addWorktree` against real git in temp repositories.
struct CLIGitWorktreeServiceAddTests {
    @Test func addFromANormalRepository() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("app")
        let service = sandbox.makeWorktreeService()

        let added = try await service.addWorktree(branch: "feature/x", in: repository)

        let expected = sandbox.directory.appendingPathComponent("app-worktrees/feature-x", isDirectory: true)
        #expect(sameFolder(added.path, expected))
        #expect(added.branch == "feature/x")
        #expect(try await added.head?.hex == sandbox.headOid(in: repository))
        #expect(!added.isMain)
        #expect(sandbox.exists(expected.appendingPathComponent("README.md")))
        #expect(try await sandbox.recordedBase(of: "feature/x", in: repository) == "main")
        let context = try await service.context(for: repository)
        #expect(context.worktrees.count == 2)
        #expect(context.worktrees.map(\.branch) == ["main", "feature/x"])
        #expect(context.existingBranches == ["feature/x", "main"])
        #expect(context.existingFolderNames == ["feature-x"])
        #expect(context.suggestedBranch == "ai-session-1")
        #expect(context.currentBranch == "main")
        #expect(!context.isSubmodule)
        #expect(!context.isBare)
        #expect(sameFolder(context.mainWorktree, repository))
        #expect(sameFolder(context.containerFolder, sandbox.directory.appendingPathComponent("app-worktrees")))
    }

    @Test func addFromInsideALinkedWorktreeLandsNextToTheMainOne() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("app")
        let service = sandbox.makeWorktreeService()
        let first = try await service.addWorktree(branch: "first", in: repository)
        let inside = try sandbox.makeDirectory("deep/folder", in: first.path)

        let second = try await service.addWorktree(branch: "second", in: inside)

        #expect(sameFolder(second.path, sandbox.directory.appendingPathComponent("app-worktrees/second")))
        #expect(try await sandbox.recordedBase(of: "second", in: repository) == "first")
        #expect(try await service.baseBranch(of: second.path) == "first")
        let context = try await service.context(for: inside)
        #expect(context.currentBranch == "first")
        #expect(sameFolder(context.mainWorktree, repository))
    }

    @Test func detachedHeadAddsWithoutRecordingABase() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("app")
        try await sandbox.git(["switch", "-q", "--detach"], in: repository)
        let service = sandbox.makeWorktreeService()

        let added = try await service.addWorktree(branch: "from-detached", in: repository)

        #expect(added.branch == "from-detached")
        #expect(try await sandbox.recordedBase(of: "from-detached", in: repository) == nil)
        #expect(try await service.context(for: repository).currentBranch == nil)
        #expect(try await service.baseBranch(of: added.path) == nil, "the main worktree is detached: nothing fits")
    }

    @Test func noCommitsIsRefusedBeforeAnythingIsCreated() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("empty", commit: false)

        await #expect(throws: GitError.noCommits) {
            try await sandbox.makeWorktreeService().addWorktree(branch: "x", in: repository)
        }
        #expect(!sandbox.exists(sandbox.directory.appendingPathComponent("empty-worktrees")))
        #expect(try await sandbox.localBranches(in: repository).isEmpty)
    }

    @Test func pathAndBranchWithSpacesAndUnicode() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("my app ü")
        let service = sandbox.makeWorktreeService()

        let added = try await service.addWorktree(branch: "tính-năng/ü", in: repository)

        let expected = sandbox.directory.appendingPathComponent("my app ü-worktrees/tính-năng-ü", isDirectory: true)
        #expect(sameFolder(added.path, expected))
        #expect(sandbox.exists(expected.appendingPathComponent("README.md")))
        #expect(added.branch == "tính-năng/ü")
        #expect(try await sandbox.recordedBase(of: "tính-năng/ü", in: repository) == "main")
        #expect(try await service.baseBranch(of: added.path) == "main")
    }

    @Test func existingTargetFolderIsRefusedAndNothingIsCreated() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("app")
        let taken = try sandbox.makeDirectory("app-worktrees/Feature-X")

        let error = await #expect(throws: GitError.self) {
            try await sandbox.makeWorktreeService().addWorktree(branch: "feature/x", in: repository)
        }
        guard case let .worktreePathExists(path) = error else {
            Issue.record("expected worktreePathExists, got \(String(describing: error))")
            return
        }
        let expected = sandbox.directory.appendingPathComponent("app-worktrees/feature-x")
        #expect(sameFolder(URL(fileURLWithPath: path), expected))
        #expect(try await sandbox.localBranches(in: repository) == ["main"])
        #expect(try FileManager.default.contentsOfDirectory(atPath: taken.path).isEmpty)
    }

    @Test(arguments: ["main", "MAIN"])
    func existingBranchIsRefused(_ name: String) async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("app")

        await #expect(throws: GitError.branchAlreadyExists(name: "main")) {
            try await sandbox.makeWorktreeService().addWorktree(branch: name, in: repository)
        }
        #expect(!sandbox.exists(sandbox.directory.appendingPathComponent("app-worktrees")))
    }

    @Test(arguments: ["a..b", "-x", "@", "HEAD", "", "has space"])
    func invalidNameIsRefused(_ name: String) async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("app")

        await #expect(throws: GitError.invalidBranchName(name: name)) {
            try await sandbox.makeWorktreeService().addWorktree(branch: name, in: repository)
        }
        #expect(try await sandbox.localBranches(in: repository) == ["main"])
    }

    @Test func notARepository() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let folder = try sandbox.makeDirectory("plain")
        let service = sandbox.makeWorktreeService()

        await #expect(throws: GitError.notARepository) {
            try await service.context(for: folder)
        }
        await #expect(throws: GitError.notARepository) {
            try await service.addWorktree(branch: "x", in: folder)
        }
    }
}
