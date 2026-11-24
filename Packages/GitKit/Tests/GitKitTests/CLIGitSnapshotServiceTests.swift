import CoreKit
import Foundation
@testable import GitKit
import Testing

/// `CLIGitSnapshotService` against real git: what a session diff lists.
struct CLIGitSnapshotServiceTests {
    private typealias Text = SessionChangeText

    @Test func listsModifiedUntrackedDeletedAndRenamedFiles() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("snap")
        try sandbox.write("keep.txt", "keep\n", in: repository)
        try sandbox.write("gone.txt", "gone\n", in: repository)
        try sandbox.write("old name.txt", (1 ... 20).map { "line \($0)\n" }.joined(), in: repository)
        try await sandbox.commitAll("base", in: repository)
        let service = sandbox.makeSnapshotService()
        let baseline = try await service.snapshot(of: repository)

        try sandbox.write("keep.txt", "keep\nmore\n", in: repository)
        try sandbox.write("new/untracked.txt", "new\n", in: repository)
        try FileManager.default.removeItem(at: repository.appendingPathComponent("gone.txt"))
        try FileManager.default.moveItem(
            at: repository.appendingPathComponent("old name.txt"),
            to: repository.appendingPathComponent("new name.txt")
        )
        let changes = try await service.changes(since: baseline.tree, in: repository)

        #expect(Text.lines(changes) == [
            "D gone.txt", "M keep.txt", "R old name.txt -> new name.txt", "A new/untracked.txt",
        ])
        #expect(changes.current.skippedLargeFiles.isEmpty)
        #expect(changes.current.tree != baseline.tree)
    }

    @Test func editsBeforeTheBaselineDoNotShow() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("snap")
        try sandbox.write("a.txt", "a\n", in: repository)
        try sandbox.write("b.txt", "b\n", in: repository)
        try await sandbox.commitAll("base", in: repository)
        try sandbox.write("a.txt", "a edited before\n", in: repository)
        try sandbox.write("before.txt", "untracked before\n", in: repository)
        let service = sandbox.makeSnapshotService()
        let baseline = try await service.snapshot(of: repository)

        #expect(try await service.changes(since: baseline.tree, in: repository).changes.isEmpty)

        try sandbox.write("b.txt", "b edited after\n", in: repository)
        let changes = try await service.changes(since: baseline.tree, in: repository)
        #expect(Text.lines(changes) == ["M b.txt"])
    }

    @Test func fileStagedInTheUserIndexIsRecordedFromTheWorktree() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("snap")
        let service = sandbox.makeSnapshotService()
        let baseline = try await service.snapshot(of: repository)

        try sandbox.write("README.md", "staged\n", in: repository)
        try await sandbox.git(["add", "README.md"], in: repository)
        try sandbox.write("README.md", "staged\nand more\n", in: repository)
        try sandbox.write("staged new.txt", "new\n", in: repository)
        try await sandbox.git(["add", "staged new.txt"], in: repository)
        let changes = try await service.changes(since: baseline.tree, in: repository)

        #expect(Text.lines(changes) == ["M README.md", "A staged new.txt"])
        let object = "\(changes.current.tree.hex):README.md"
        let content = try await sandbox.gitOutput(["cat-file", "-p", object], in: repository)
        #expect(content == "staged\nand more\n")
    }

    @Test func snapshotFromASubfolderCoversTheWholeRepository() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("snap")
        let subfolder = try sandbox.makeDirectory("sub", in: repository)
        let service = sandbox.makeSnapshotService()
        let baseline = try await service.snapshot(of: subfolder)

        try sandbox.write("top.txt", "top\n", in: repository)
        try sandbox.write("sub/inner.txt", "inner\n", in: repository)
        let changes = try await service.changes(since: baseline.tree, in: subfolder)

        #expect(Text.lines(changes) == ["A sub/inner.txt", "A top.txt"])
    }

    @Test func identicalWorktreeGivesTheSameTree() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("snap")
        let service = sandbox.makeSnapshotService()

        let first = try await service.snapshot(of: repository)
        let second = try await service.snapshot(of: repository)
        let headTree = try await sandbox.gitOutput(["rev-parse", "HEAD^{tree}"], in: repository)

        #expect(first == second)
        #expect(first.tree.hex + "\n" == headTree)
    }

    @Test func missingBaselineIsACommandFailure() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("snap")
        let missing = try GitTreeID(hex: String(repeating: "1", count: GitTreeID.sha1Length))

        await #expect(throws: GitError.commandFailed(exitCode: 128)) {
            try await sandbox.makeSnapshotService().changes(since: missing, in: repository)
        }
    }

    @Test func notARepository() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let folder = try sandbox.makeDirectory("plain")

        await #expect(throws: GitError.notARepository) {
            try await sandbox.makeSnapshotService().snapshot(of: folder)
        }
    }
}
