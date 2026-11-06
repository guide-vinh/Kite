import CoreKit
import Foundation
import GitKit
import Testing

/// `CLIGitDiffService.sizes` against real git.
struct CLIGitDiffSizesTests {
    private func sizes(
        _ sandbox: GitTestSandbox, _ path: String, _ source: GitDiffSource, original: String? = nil, in repo: URL
    ) async throws -> GitDiffSizes {
        let request = GitDiffRequest(
            path: GitRepositoryPath(path), originalPath: original.map { GitRepositoryPath($0) }, source: source
        )
        return try await sandbox.makeDiffService().sizes(request, in: repo)
    }

    @Test func modifiedFileHasBothSidesOnEachSource() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repo = try await sandbox.makeRepository("sizes")
        try sandbox.write("f.txt", "12345", in: repo)
        try await sandbox.commitAll("base", in: repo)
        try sandbox.write("f.txt", "1234567", in: repo)
        try await sandbox.git(["add", "f.txt"], in: repo)
        try sandbox.write("f.txt", "123456789", in: repo)

        #expect(try await sizes(sandbox, "f.txt", .staged, in: repo) == GitDiffSizes(old: 5, new: 7))
        #expect(try await sizes(sandbox, "f.txt", .unstaged, in: repo) == GitDiffSizes(old: 7, new: 9))
    }

    @Test func addedFileHasNoOldSide() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repo = try await sandbox.makeRepository("sizes")
        try sandbox.write("base.txt", "base", in: repo)
        try await sandbox.commitAll("base", in: repo)
        try sandbox.write("new.txt", "123", in: repo)
        #expect(try await sizes(sandbox, "new.txt", .untracked, in: repo) == GitDiffSizes(old: nil, new: 3))
        try await sandbox.git(["add", "new.txt"], in: repo)
        #expect(try await sizes(sandbox, "new.txt", .staged, in: repo) == GitDiffSizes(old: nil, new: 3))
    }

    @Test func deletedFileHasNoNewSide() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repo = try await sandbox.makeRepository("sizes")
        try sandbox.write("gone.txt", "1234", in: repo)
        try await sandbox.commitAll("base", in: repo)
        try FileManager.default.removeItem(at: repo.appending(path: "gone.txt"))
        #expect(try await sizes(sandbox, "gone.txt", .unstaged, in: repo) == GitDiffSizes(old: 4, new: nil))
        try await sandbox.git(["add", "-A"], in: repo)
        #expect(try await sizes(sandbox, "gone.txt", .staged, in: repo) == GitDiffSizes(old: 4, new: nil))
    }

    @Test func stagedRenameReadsTheOldSideFromTheOriginalPath() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repo = try await sandbox.makeRepository("sizes")
        try sandbox.write("old.txt", "12345678", in: repo)
        try await sandbox.commitAll("base", in: repo)
        try await sandbox.git(["mv", "old.txt", "new.txt"], in: repo)
        #expect(
            try await sizes(sandbox, "new.txt", .staged, original: "old.txt", in: repo)
                == GitDiffSizes(old: 8, new: 8)
        )
    }

    @Test func noCommitsYetHasNoOldSide() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repo = try await sandbox.makeRepository("sizes")
        try sandbox.write("first.txt", "12", in: repo)
        try await sandbox.git(["add", "first.txt"], in: repo)
        #expect(try await sizes(sandbox, "first.txt", .staged, in: repo) == GitDiffSizes(old: nil, new: 2))
    }

    /// `:1:name` would be stage 1 of `name`: the index side must spell out stage 0.
    @Test func pathsThatLookLikeStageSpecsAndUnicodeNamesWork() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repo = try await sandbox.makeRepository("sizes")
        try sandbox.write("1:name", "123", in: repo)
        try sandbox.write("tệp có dấu.txt", "12345", in: repo)
        try await sandbox.git(["add", "-A"], in: repo)
        #expect(try await sizes(sandbox, "1:name", .staged, in: repo) == GitDiffSizes(old: nil, new: 3))
        #expect(try await sizes(sandbox, "tệp có dấu.txt", .staged, in: repo) == GitDiffSizes(old: nil, new: 5))
    }
}
