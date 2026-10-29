import CoreKit
import Foundation
import GitKit
import Testing

/// `CLIGitService` against real git in temp repositories.
struct CLIGitServiceStatusTests {
    private func branch(_ head: GitHead) -> GitBranchInfo {
        GitBranchInfo(head: head, upstream: nil, aheadBehind: nil)
    }

    @Test func cleanRepositoryWithCommit() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("clean")
        let oid = try await sandbox.headOid(in: repository)

        let result = try await sandbox.makeService().status(at: repository)

        #expect(result.status == GitStatus(branch: branch(.branch(name: "main", oid: oid)), changes: []))
        #expect(result.operation == .none)
        #expect(try result.root.path == GitTestSandbox.realPath(repository).path)
    }

    @Test func untrackedFile() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("untracked")
        try sandbox.write("notes.txt", "n\n", in: repository)

        let result = try await sandbox.makeService().status(at: repository)

        #expect(result.status.changes == [.untracked("notes.txt")])
        #expect(result.status.untracked == [.untracked("notes.txt")])
    }

    @Test func stagedAndUnstagedSameFile() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("both")
        try sandbox.write("a.txt", "1\n", in: repository)
        try await sandbox.commitAll("a", in: repository)
        try sandbox.write("a.txt", "2\n", in: repository)
        try await sandbox.git(["add", "a.txt"], in: repository)
        try sandbox.write("a.txt", "3\n", in: repository)

        let result = try await sandbox.makeService().status(at: repository)

        let expected = GitFileChange.make("a.txt", .modified, .modified)
        #expect(result.status.changes == [expected])
        #expect(result.status.staged == [expected])
        #expect(result.status.unstaged == [expected])
    }

    @Test func stagedRenameHasOriginalPath() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("rename")
        try sandbox.write("old.txt", "some content that git can track\n", in: repository)
        try await sandbox.commitAll("old", in: repository)
        try await sandbox.git(["mv", "old.txt", "new.txt"], in: repository)

        let result = try await sandbox.makeService().status(at: repository)

        #expect(result.status.changes == [
            .make("new.txt", .renamed, .unmodified, kind: .renamedOrCopied, originalPath: "old.txt"),
        ])
    }

    @Test func deletedUnstagedAndStaged() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("deleted")
        let unstaged = try sandbox.write("a.txt", "a\n", in: repository)
        try sandbox.write("b.txt", "b\n", in: repository)
        try await sandbox.commitAll("ab", in: repository)
        try FileManager.default.removeItem(at: unstaged)
        try await sandbox.git(["rm", "-q", "b.txt"], in: repository)

        let result = try await sandbox.makeService().status(at: repository)

        #expect(result.status.changes == [
            .make("a.txt", .unmodified, .deleted),
            .make("b.txt", .deleted, .unmodified),
        ])
    }

    @Test func detachedHeadReportsCommitOid() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("detached")
        let oid = try await sandbox.headOid(in: repository)
        try await sandbox.git(["checkout", "-q", "--detach"], in: repository)

        let result = try await sandbox.makeService().status(at: repository)

        #expect(result.status == GitStatus(branch: branch(.detached(oid: oid)), changes: []))
        #expect(result.operation == .none)
    }

    @Test func noCommitsYetIsUnborn() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("unborn", commit: false)

        let result = try await sandbox.makeService().status(at: repository)

        #expect(result.status == GitStatus(branch: branch(.unborn(name: "main")), changes: []))
        #expect(result.operation == .none)
    }

    @Test func statusFromSubdirectoryUsesRepositoryRoot() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("nested")
        let subdirectory = try sandbox.makeDirectory("src/deep", in: repository)
        try sandbox.write("x.txt", "x\n", in: subdirectory)
        try sandbox.write("top.txt", "t\n", in: repository)

        let result = try await sandbox.makeService().status(at: subdirectory)

        #expect(try result.root.path == GitTestSandbox.realPath(repository).path)
        #expect(result.status.changes == [.untracked("src/deep/x.txt"), .untracked("top.txt")])
    }
}
