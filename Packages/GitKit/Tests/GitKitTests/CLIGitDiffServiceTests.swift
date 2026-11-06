import CoreKit
import Foundation
import GitKit
import Testing

/// `CLIGitDiffService` against real git.
struct CLIGitDiffServiceTests {
    private typealias Fixture = DiffFixture

    private func diff(
        _ sandbox: GitTestSandbox,
        _ path: String,
        _ source: GitDiffSource,
        original: String? = nil,
        in repository: URL
    ) async throws -> GitDiffResult {
        let request = GitDiffRequest(
            path: GitRepositoryPath(path), originalPath: original.map { GitRepositoryPath($0) }, source: source
        )
        return try await sandbox.makeDiffService().diff(request, in: repository)
    }

    private func fileDiff(_ result: GitDiffResult) throws -> GitFileDiff {
        guard case let .diff(diff) = result else {
            throw GitError.parseFailed(detail: "expected a diff, got \(result)")
        }
        return diff
    }

    @Test func unstagedAndStagedSidesAreSeparate() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("diff")
        try sandbox.write("f.txt", "one\ntwo\nthree\n", in: repository)
        try await sandbox.commitAll("base", in: repository)
        try sandbox.write("f.txt", "one\nTWO\nthree\n", in: repository)
        try await sandbox.git(["add", "f.txt"], in: repository)
        try sandbox.write("f.txt", "one\nTWO\nthree\nfour\n", in: repository)

        let staged = try await fileDiff(diff(sandbox, "f.txt", .staged, in: repository))
        let unstaged = try await fileDiff(diff(sandbox, "f.txt", .unstaged, in: repository))

        #expect(staged.change == .modified)
        #expect(staged.hunks.flatMap(\.lines) == [
            Fixture.context("one", 1, 1), Fixture.deletion("two", 2), Fixture.addition("TWO", 2),
            Fixture.context("three", 3, 3),
        ])
        #expect(unstaged.hunks.flatMap(\.lines) == [
            Fixture.context("one", 1, 1), Fixture.context("TWO", 2, 2), Fixture.context("three", 3, 3),
            Fixture.addition("four", 4),
        ])
    }

    @Test func stagedRenameWithOriginalPath() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("diff")
        try sandbox.write("old name.txt", (1 ... 10).map { "line \($0)\n" }.joined(), in: repository)
        try await sandbox.commitAll("base", in: repository)
        try await sandbox.git(["mv", "old name.txt", "new name.txt"], in: repository)
        try sandbox.write("new name.txt", (1 ... 10).map { "line \($0)\n" }.joined() + "line 11\n", in: repository)
        try await sandbox.git(["add", "new name.txt"], in: repository)

        let diff = try await fileDiff(diff(sandbox, "new name.txt", .staged, original: "old name.txt", in: repository))

        #expect(diff.change == .renamed)
        #expect(diff.similarity.map { $0 >= 50 && $0 < 100 } == true)
        #expect(diff.hunks.flatMap(\.lines).filter { $0.kind != .context } == [Fixture.addition("line 11", 11)])
    }

    @Test func untrackedFileIsAllAdditions() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("diff")
        try sandbox.write("dir/new.txt", "a\nb\n", in: repository)

        let diff = try await fileDiff(diff(sandbox, "dir/new.txt", .untracked, in: repository))

        #expect(diff.change == .added)
        #expect(diff.newMode == "100644")
        #expect(diff.hunks.flatMap(\.lines) == [Fixture.addition("a", 1), Fixture.addition("b", 2)])
    }

    @Test func binaryFile() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("diff")
        let file = repository.appendingPathComponent("blob.bin")
        try Data([0, 1, 2, 3, 0, 255]).write(to: file)
        try await sandbox.commitAll("base", in: repository)
        try Data([0, 9, 9, 9, 0, 255]).write(to: file)

        let diff = try await fileDiff(diff(sandbox, "blob.bin", .unstaged, in: repository))

        #expect(diff == GitFileDiff(change: .modified, isBinary: true))
    }

    @Test func modeChange() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("diff")
        let script = try sandbox.write("run.sh", "echo hi\n", in: repository)
        try await sandbox.commitAll("base", in: repository)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)

        let diff = try await fileDiff(diff(sandbox, "run.sh", .unstaged, in: repository))

        #expect(diff == GitFileDiff(change: .modified, oldMode: "100644", newMode: "100755"))
    }

    @Test func crlfFile() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("diff")
        try sandbox.write("win.txt", "a\r\nb\r\n", in: repository)
        try await sandbox.commitAll("base", in: repository)
        try sandbox.write("win.txt", "a\r\nc\r\n", in: repository)

        let lines = try await fileDiff(diff(sandbox, "win.txt", .unstaged, in: repository)).hunks.flatMap(\.lines)

        #expect(lines.map(\.text) == ["a", "b", "c"])
        #expect(lines.map(\.hasCarriageReturn) == [true, true, true])
    }

    @Test func fileWithNewlineInName() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("diff")
        let name = "line\nbreak ü.txt"
        try sandbox.write(name, "old\n", in: repository)
        try await sandbox.commitAll("base", in: repository)
        try sandbox.write(name, "new\n", in: repository)
        try sandbox.write("other\nfile.txt", "untracked\n", in: repository)

        let unstaged = try await fileDiff(diff(sandbox, name, .unstaged, in: repository))
        let untracked = try await fileDiff(diff(sandbox, "other\nfile.txt", .untracked, in: repository))

        #expect(unstaged.hunks.flatMap(\.lines) == [Fixture.deletion("old", 1), Fixture.addition("new", 1)])
        #expect(untracked.hunks.flatMap(\.lines) == [Fixture.addition("untracked", 1)])
    }

    @Test func pathspecMagicCharactersAreLiteral() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("diff")
        try sandbox.write("*.txt", "star\n", in: repository)
        try sandbox.write("b.txt", "b\n", in: repository)
        try await sandbox.commitAll("base", in: repository)
        try sandbox.write("b.txt", "b changed\n", in: repository)

        #expect(try await diff(sandbox, "*.txt", .unstaged, in: repository) == .noChanges)
    }

    @Test func tooLargeByLinesAndByBytes() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("diff")
        try sandbox.write("big.txt", (1 ... 50).map { "line \($0)\n" }.joined(), in: repository)
        let request = GitDiffRequest(path: GitRepositoryPath("big.txt"), source: .untracked)

        #expect(try await sandbox.makeDiffService(maxLines: 49).diff(request, in: repository) == .tooLarge)
        #expect(try await sandbox.makeDiffService(maxOutputBytes: 100).diff(request, in: repository) == .tooLarge)
        #expect(try await sandbox.makeDiffService(maxLines: 50).diff(request, in: repository) != .tooLarge)
    }

    @Test func conflictedFileIsUnmerged() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("diff")
        try sandbox.write("a.txt", "base\n", in: repository)
        try await sandbox.commitAll("base", in: repository)
        try await sandbox.git(["switch", "-q", "-c", "side"], in: repository)
        try sandbox.write("a.txt", "side\n", in: repository)
        try await sandbox.commitAll("side", in: repository)
        try await sandbox.git(["switch", "-q", "main"], in: repository)
        try sandbox.write("a.txt", "main\n", in: repository)
        try await sandbox.commitAll("main", in: repository)
        try await sandbox.git(["merge", "-q", "side"], in: repository, expectExit: 1)

        // `git diff --cached` of a conflicted path prints a notice, not a patch; the `ls-files --unmerged` pre-check
        // answers before it runs.
        let raw = try await sandbox.gitOutput(["diff", "--cached", "--no-color", "--", "a.txt"], in: repository)
        #expect(!raw.hasPrefix("diff "))
        #expect(try await diff(sandbox, "a.txt", .unstaged, in: repository) == .unmerged)
        #expect(try await diff(sandbox, "a.txt", .staged, in: repository) == .unmerged)
        #expect(try await diff(sandbox, "README.md", .staged, in: repository) == .noChanges)
    }

    /// A file replaced by a symlink: git prints a delete and an add section; the result is one type change.
    @Test func fileReplacedBySymlinkIsTypeChange() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("diff")
        let link = try sandbox.write("l", "target\n", in: repository)
        try await sandbox.commitAll("base", in: repository)
        try FileManager.default.removeItem(at: link)
        try FileManager.default.createSymbolicLink(atPath: link.path, withDestinationPath: "README.md")

        let unstaged = try await fileDiff(diff(sandbox, "l", .unstaged, in: repository))
        try await sandbox.git(["add", "l"], in: repository)
        let staged = try await fileDiff(diff(sandbox, "l", .staged, in: repository))

        var target = Fixture.addition("README.md", 1)
        target.isMissingFinalNewline = true
        for diff in [unstaged, staged] {
            #expect(diff.change == .typeChanged)
            #expect(diff.oldMode == "100644")
            #expect(diff.newMode == "120000")
            #expect(diff.hunks.flatMap(\.lines) == [Fixture.deletion("target", 1), target])
        }
    }

    @Test func noChanges() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("diff")

        #expect(try await diff(sandbox, "README.md", .unstaged, in: repository) == .noChanges)
        #expect(try await diff(sandbox, "README.md", .staged, in: repository) == .noChanges)
    }

    @Test func nonUTF8PathIsUnsupported() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("diff")
        let request = GitDiffRequest(path: GitRepositoryPath(bytes: [0x61, 0xFF]), source: .unstaged)

        await #expect(throws: GitError.unsupportedPath) {
            try await sandbox.makeDiffService().diff(request, in: repository)
        }
    }
}
