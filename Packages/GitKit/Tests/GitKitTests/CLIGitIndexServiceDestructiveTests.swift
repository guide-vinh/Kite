import CoreKit
import Foundation
import GitKit
import Testing

/// Discard and delete-untracked against real git.
struct CLIGitIndexServiceDestructiveTests {
    private func exists(_ name: String, in repository: URL) -> Bool {
        FileManager.default.fileExists(atPath: repository.appendingPathComponent(name).path)
    }

    @Test func discardRestoresWorktreeFromIndexAndKeepsStagedContent() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("discard")
        try sandbox.write("f.txt", "v1\n", in: repository)
        try sandbox.write("g.txt", "g1\n", in: repository)
        try await sandbox.commitAll("base", in: repository)
        try sandbox.write("f.txt", "v2\n", in: repository)
        try await sandbox.git(["add", "f.txt"], in: repository)
        try sandbox.write("f.txt", "v3\n", in: repository)
        try sandbox.write("g.txt", "g2\n", in: repository)

        try await sandbox.makeIndexService().discardWorktreeChangesDestructively(
            [GitRepositoryPath("f.txt")], in: repository
        )

        #expect(try String(contentsOf: repository.appendingPathComponent("f.txt"), encoding: .utf8) == "v2\n")
        #expect(try String(contentsOf: repository.appendingPathComponent("g.txt"), encoding: .utf8) == "g2\n")
        #expect(try await sandbox.makeService().status(at: repository).status.changes == [
            .make("f.txt", .modified, .unmodified), .make("g.txt", .unmodified, .modified),
        ])
    }

    @Test func deleteUntrackedRemovesOnlyTheGivenUntrackedFiles() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("clean")
        try sandbox.write(".gitignore", "*.log\n", in: repository)
        try await sandbox.commitAll("ignore logs", in: repository)
        try sandbox.write("gone.txt", "bye\n", in: repository)
        try sandbox.write("new dir/inner ü.txt", "bye too\n", in: repository)
        try sandbox.write("keep.txt", "untracked, not passed\n", in: repository)
        try sandbox.write("ignored.log", "ignored\n", in: repository)
        try sandbox.write("*", "star\n", in: repository)

        try await sandbox.makeIndexService().deleteUntrackedFilesDestructively(
            ["gone.txt", "new dir/inner ü.txt", "README.md", "ignored.log"].map { GitRepositoryPath($0) },
            in: repository
        )

        #expect(!exists("gone.txt", in: repository))
        #expect(!exists("new dir/inner ü.txt", in: repository))
        #expect(exists("README.md", in: repository))
        #expect(exists("ignored.log", in: repository))
        #expect(exists("keep.txt", in: repository))
        #expect(exists("*", in: repository))
    }

    @Test func literalStarDeletesOnlyTheStarFile() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("clean")
        try sandbox.write("*", "star\n", in: repository)
        try sandbox.write("other.txt", "other\n", in: repository)

        try await sandbox.makeIndexService().deleteUntrackedFilesDestructively([GitRepositoryPath("*")], in: repository)

        #expect(!exists("*", in: repository))
        #expect(exists("other.txt", in: repository))
    }

    @Test func nonUTF8PathIsUnsupportedAndNothingIsDeleted() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("clean")
        try sandbox.write("gone.txt", "bye\n", in: repository)

        await #expect(throws: GitError.unsupportedPath) {
            try await sandbox.makeIndexService().deleteUntrackedFilesDestructively(
                [GitRepositoryPath("gone.txt"), GitRepositoryPath(bytes: [0x61, 0xFF])], in: repository
            )
        }
        #expect(exists("gone.txt", in: repository))
    }
}
