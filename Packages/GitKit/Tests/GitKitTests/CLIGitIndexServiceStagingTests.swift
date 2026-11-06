import CoreKit
import Foundation
import GitKit
import Testing

/// Stage / unstage against real git, verified through `CLIGitService.status`.
struct CLIGitIndexServiceStagingTests {
    /// Names that break naive pathspec handling: newline, space, unicode, a leading `-`, and `*` (literal: it must
    /// not match `other.txt`).
    static let unusualNames = ["line\nbreak.txt", "with space.txt", "tiếng việt ü.txt", "-dash.txt", "*"]

    private func changes(_ sandbox: GitTestSandbox, _ repository: URL) async throws -> [GitFileChange] {
        try await sandbox.makeService().status(at: repository).status.changes
    }

    private func paths(_ names: [String]) -> [GitRepositoryPath] {
        names.map { GitRepositoryPath($0) }
    }

    @Test func stageAndUnstageUnusualNames() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("stage")
        for name in Self.unusualNames + ["other.txt"] {
            try sandbox.write(name, "content\n", in: repository)
        }
        let service = sandbox.makeIndexService()

        try await service.stage(paths(Self.unusualNames), in: repository)

        let staged = try await changes(sandbox, repository)
        #expect(Set(staged.filter { $0.indexStatus == .added }.map(\.path)) == Set(Self.unusualNames))
        #expect(staged.filter { $0.kind == .untracked }.map(\.path) == ["other.txt"])

        try await service.unstage(paths(Self.unusualNames), in: repository)

        let unstaged = try await changes(sandbox, repository)
        #expect(Set(unstaged.map(\.path)) == Set(Self.unusualNames + ["other.txt"]))
        #expect(unstaged.allSatisfy { $0.kind == .untracked })
    }

    @Test func unstageOnUnbornBranch() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("unborn", commit: false)
        try sandbox.write("a.txt", "a\n", in: repository)
        try sandbox.write("b.txt", "b\n", in: repository)
        let service = sandbox.makeIndexService()
        try await service.stage(paths(["a.txt", "b.txt"]), in: repository)

        try await service.unstage(paths(["a.txt"]), in: repository)

        #expect(try await changes(sandbox, repository) == [.make("b.txt", .added, .unmodified), .untracked("a.txt")])
    }

    @Test func unstageStagedRenameWithBothPaths() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("rename")
        try await sandbox.git(["mv", "README.md", "MOVED.md"], in: repository)
        let rename = try #require(try await changes(sandbox, repository).first)
        #expect(rename.kind == .renamedOrCopied)

        try await sandbox.makeIndexService().unstage(
            [rename.repositoryPath, #require(rename.originalRepositoryPath)], in: repository
        )

        #expect(try await changes(sandbox, repository) == [
            .make("README.md", .unmodified, .deleted), .untracked("MOVED.md"),
        ])
    }

    @Test func stageAllAndUnstageAllOnBornBranch() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("all")
        try sandbox.write("tracked.txt", "v1\n", in: repository)
        try await sandbox.commitAll("tracked", in: repository)
        try sandbox.write("README.md", "edited\n", in: repository)
        try FileManager.default.removeItem(at: repository.appendingPathComponent("tracked.txt"))
        try sandbox.write("new.txt", "new\n", in: repository)
        let service = sandbox.makeIndexService()

        try await service.stageAll(in: repository)
        #expect(try await changes(sandbox, repository) == [
            .make("README.md", .modified, .unmodified), .make("new.txt", .added, .unmodified),
            .make("tracked.txt", .deleted, .unmodified),
        ])

        try await service.unstageAll(in: repository)
        #expect(try await changes(sandbox, repository) == [
            .make("README.md", .unmodified, .modified), .make("tracked.txt", .unmodified, .deleted),
            .untracked("new.txt"),
        ])
    }

    @Test func stageAllAndUnstageAllOnUnbornBranch() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("unborn", commit: false)
        try sandbox.write("a.txt", "a\n", in: repository)
        try sandbox.write("dir/b.txt", "b\n", in: repository)
        let service = sandbox.makeIndexService()

        try await service.stageAll(in: repository)
        #expect(try await changes(sandbox, repository) == [
            .make("a.txt", .added, .unmodified), .make("dir/b.txt", .added, .unmodified),
        ])

        try await service.unstageAll(in: repository)
        #expect(try await changes(sandbox, repository) == [.untracked("a.txt"), .untracked("dir/b.txt")])

        try await service.unstageAll(in: repository)
        #expect(try await changes(sandbox, repository).count == 2)
    }

    @Test func unstageAllDuringMergeKeepsTheMerge() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("merge")
        try await sandbox.git(["switch", "-q", "-c", "side"], in: repository)
        try sandbox.write("side.txt", "side\n", in: repository)
        try await sandbox.commitAll("side", in: repository)
        try await sandbox.git(["switch", "-q", "main"], in: repository)
        try sandbox.write("main.txt", "main\n", in: repository)
        try await sandbox.commitAll("main", in: repository)
        try await sandbox.git(["merge", "-q", "--no-ff", "--no-commit", "side"], in: repository)
        #expect(try await sandbox.makeService().status(at: repository).operation == .merging)

        try await sandbox.makeIndexService().unstageAll(in: repository)

        let status = try await sandbox.makeService().status(at: repository)
        #expect(status.operation == .merging)
        #expect(status.status.changes == [.untracked("side.txt")])
    }

    @Test func emptyPathListsRunNothing() async throws {
        let runner = FakeProcessRunner(outcomes: [])
        let service = FakeGit.indexService(runner)

        try await service.stage([], in: FakeGit.root)
        try await service.unstage([], in: FakeGit.root)
        try await service.discardWorktreeChangesDestructively([], in: FakeGit.root)
        try await service.deleteUntrackedFilesDestructively([], in: FakeGit.root)

        #expect(await runner.calls.isEmpty)
    }
}
