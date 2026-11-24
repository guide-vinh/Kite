import CoreKit
import Foundation
@testable import GitKit
import Testing

/// `CLIGitSnapshotService` in unusual repository states: no commits, detached HEAD, merge conflict, submodule,
/// linked worktree.
struct CLIGitSnapshotStateTests {
    private typealias Text = SessionChangeText

    @Test func noCommitsAndNoIndexYet() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("fresh", commit: false)
        let service = sandbox.makeSnapshotService()
        let baseline = try await service.snapshot(of: repository)

        try sandbox.write("first.txt", "first\n", in: repository)
        let changes = try await service.changes(since: baseline.tree, in: repository)

        #expect(Text.lines(changes) == ["A first.txt"])
        #expect(!FileManager.default.fileExists(atPath: repository.appendingPathComponent(".git/index").path))
    }

    @Test func noCommitsWithStagedFiles() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("fresh", commit: false)
        try sandbox.write("staged.txt", "staged\n", in: repository)
        try await sandbox.git(["add", "staged.txt"], in: repository)
        let service = sandbox.makeSnapshotService()
        let baseline = try await service.snapshot(of: repository)

        try sandbox.write("staged.txt", "staged\nedited\n", in: repository)
        let changes = try await service.changes(since: baseline.tree, in: repository)

        #expect(Text.lines(changes) == ["M staged.txt"])
    }

    @Test func detachedHead() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("detached")
        try await sandbox.git(["checkout", "-q", "--detach"], in: repository)
        let service = sandbox.makeSnapshotService()
        let baseline = try await service.snapshot(of: repository)

        try sandbox.write("README.md", "edited\n", in: repository)
        #expect(try await Text.lines(service.changes(since: baseline.tree, in: repository)) == ["M README.md"])
    }

    @Test func mergeInProgressWithAConflictedFile() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("merge")
        try await sandbox.git(["checkout", "-q", "-b", "other"], in: repository)
        try sandbox.write("README.md", "other side\n", in: repository)
        try await sandbox.commitAll("other", in: repository)
        try await sandbox.git(["checkout", "-q", "main"], in: repository)
        try sandbox.write("README.md", "main side\n", in: repository)
        try await sandbox.commitAll("main", in: repository)
        try await sandbox.git(["merge", "-q", "other"], in: repository, expectExit: 1)
        let service = sandbox.makeSnapshotService()
        let baseline = try await service.snapshot(of: repository)

        let object = "\(baseline.tree.hex):README.md"
        let recorded = try await sandbox.gitOutput(["cat-file", "-p", object], in: repository)
        #expect(recorded.contains("<<<<<<<"))
        try sandbox.write("README.md", "resolved\n", in: repository)
        #expect(try await Text.lines(service.changes(since: baseline.tree, in: repository)) == ["M README.md"])
        let unmerged = try await sandbox.gitOutput(["ls-files", "--unmerged"], in: repository)
        #expect(!unmerged.isEmpty)
    }

    @Test func submoduleCommitChangeShowsAsModified() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        _ = try await sandbox.makeRepository("library")
        let repository = try await sandbox.makeRepository("app")
        try await sandbox.git(
            ["-c", "protocol.file.allow=always", "submodule", "add", "-q", "../library", "lib"], in: repository
        )
        try await sandbox.git(["commit", "-q", "-m", "add submodule"], in: repository)
        let service = sandbox.makeSnapshotService()
        let baseline = try await service.snapshot(of: repository)

        let submodule = repository.appendingPathComponent("lib", isDirectory: true)
        try sandbox.write("more.txt", "more\n", in: submodule)
        try await sandbox.commitAll("more", in: submodule)
        let changes = try await service.changes(since: baseline.tree, in: repository)

        #expect(Text.lines(changes) == ["M lib"])
    }

    @Test func linkedWorktreeUsesItsOwnIndex() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("main-checkout")
        let linked = sandbox.directory.appendingPathComponent("linked", isDirectory: true)
        try await sandbox.git(["worktree", "add", "-q", "-b", "side", linked.path], in: repository)
        try sandbox.write("only-linked.txt", "staged in linked\n", in: linked)
        try await sandbox.git(["add", "only-linked.txt"], in: linked)
        let service = sandbox.makeSnapshotService()
        let baseline = try await service.snapshot(of: linked)

        try sandbox.write("only-linked.txt", "edited\n", in: linked)
        try sandbox.write("main-only.txt", "main\n", in: repository)
        let changes = try await service.changes(since: baseline.tree, in: linked)

        #expect(Text.lines(changes) == ["M only-linked.txt"])
    }
}
