import CoreKit
import Foundation
@testable import GitKit
import Testing

/// `CLIGitHunkService` against real git: stage, unstage and discard one hunk of two, per kind of file.
struct CLIGitHunkServiceTests {
    private typealias Box = HunkSandbox

    @Test func stageOneHunkOfTwo() async throws {
        let box = try await Box("stage")
        defer { box.remove() }
        try await box.commit(["f.txt": Box.twentyLines])
        try box.write("f.txt", Box.twoEdits())

        try await box.service.stageHunk(box.selection("f.txt", .unstaged, hunk: 1), in: box.repository)

        #expect(try await box.indexText("f.txt") == Box.twoEdits(first: "line 2"))
        #expect(try box.worktreeText("f.txt") == Box.twoEdits())
        #expect(try await box.fileDiff("f.txt", .unstaged).hunks.count == 1)
    }

    @Test func unstageOneHunkOfTwo() async throws {
        let box = try await Box("unstage")
        defer { box.remove() }
        try await box.commit(["f.txt": Box.twentyLines])
        try box.write("f.txt", Box.twoEdits())
        try await box.git(["add", "f.txt"])

        try await box.service.unstageHunk(box.selection("f.txt", .staged, hunk: 0), in: box.repository)

        #expect(try await box.indexText("f.txt") == Box.twoEdits(first: "line 2"))
        #expect(try box.worktreeText("f.txt") == Box.twoEdits())
    }

    @Test func discardOneHunkOfTwoLeavesTheIndexAlone() async throws {
        let box = try await Box("discard")
        defer { box.remove() }
        try await box.commit(["f.txt": Box.twentyLines])
        try box.write("f.txt", Box.twoEdits(first: "line 2"))
        try await box.git(["add", "f.txt"])
        try box.write("f.txt", Box.twoEdits())

        try await box.service.discardHunkDestructively(box.selection("f.txt", .unstaged), in: box.repository)

        #expect(try box.worktreeText("f.txt") == Box.twoEdits(first: "line 2"))
        #expect(try await box.indexText("f.txt") == Box.twoEdits(first: "line 2"))
        #expect(try await box.rawDiff(cached: false).isEmpty)
    }

    @Test func stageUntrackedFileAsItsOnlyHunk() async throws {
        let box = try await Box("untracked")
        defer { box.remove() }
        try box.write("new.txt", "a\nb\n")

        try await box.service.stageHunk(box.selection("new.txt", .untracked), in: box.repository)

        #expect(try await box.indexText("new.txt") == "a\nb\n")
    }

    @Test func unstageStagedNewFileOnUnbornBranch() async throws {
        let box = try await Box("unborn", commit: false)
        defer { box.remove() }
        try box.write("new.txt", "a\n")
        try box.write("keep.txt", "k\n")
        try await box.git(["add", "new.txt", "keep.txt"])

        try await box.service.unstageHunk(box.selection("new.txt", .staged), in: box.repository)

        let staged = try await box.sandbox.gitOutput(["ls-files", "--cached"], in: box.repository)
        #expect(staged == "keep.txt\n")
        #expect(try box.worktreeText("new.txt") == "a\n")
    }

    @Test func stageAndDiscardADeletion() async throws {
        let box = try await Box("deleted")
        defer { box.remove() }
        try await box.commit(["gone.txt": "x\ny\n", "back.txt": "p\nq\n"])
        try FileManager.default.removeItem(at: box.repository.appendingPathComponent("gone.txt"))
        try FileManager.default.removeItem(at: box.repository.appendingPathComponent("back.txt"))

        try await box.service.stageHunk(box.selection("gone.txt", .unstaged), in: box.repository)
        try await box.service.discardHunkDestructively(box.selection("back.txt", .unstaged), in: box.repository)

        let staged = try await box.sandbox.gitOutput(["diff", "--cached", "--name-status"], in: box.repository)
        #expect(staged == "D\tgone.txt\n")
        #expect(try box.worktreeText("back.txt") == "p\nq\n")
    }

    @Test func unstageAStagedDeletion() async throws {
        let box = try await Box("staged-deletion")
        defer { box.remove() }
        try await box.commit(["gone.txt": "x\n"])
        try await box.git(["rm", "-q", "gone.txt"])

        try await box.service.unstageHunk(box.selection("gone.txt", .staged), in: box.repository)

        #expect(try await box.indexText("gone.txt") == "x\n")
        #expect(try await box.rawDiff(cached: true).isEmpty)
    }

    @Test func unstageAHunkOfAStagedRenameKeepsTheRename() async throws {
        let box = try await Box("rename")
        defer { box.remove() }
        try await box.commit(["old name.txt": Box.twentyLines])
        try await box.git(["mv", "old name.txt", "new name.txt"])
        try box.write("new name.txt", Box.twoEdits())
        try await box.git(["add", "new name.txt"])

        let selection = try await box.selection("new name.txt", .staged, hunk: 1, original: "old name.txt")
        #expect(selection.file.change == .renamed)
        try await box.service.unstageHunk(selection, in: box.repository)

        #expect(try await box.indexText("new name.txt") == Box.twoEdits(second: "line 18"))
        let status = try await box.sandbox.gitOutput(["diff", "--cached", "-M", "--name-status"], in: box.repository)
        #expect(status.hasPrefix("R"))
    }

    @Test(arguments: ["tiếng việt ü.txt", "with space.txt", "line\nbreak.txt", "quote\"back\\slash.txt", "-dash.txt"])
    func unusualPaths(_ name: String) async throws {
        let box = try await Box("paths")
        defer { box.remove() }
        try await box.commit([name: Box.twentyLines])
        try box.write(name, Box.twoEdits())

        try await box.service.stageHunk(box.selection(name, .unstaged, hunk: 0), in: box.repository)

        #expect(try await box.indexText(name) == Box.twoEdits(second: "line 18"))
    }

    @Test func missingFinalNewlineOnBothSides() async throws {
        let box = try await Box("eof")
        defer { box.remove() }
        try await box.commit(["f.txt": "a\nb"])
        try box.write("f.txt", "a\nb\nc")

        try await box.service.stageHunk(box.selection("f.txt", .unstaged), in: box.repository)
        #expect(try await box.indexText("f.txt") == "a\nb\nc")

        try box.write("f.txt", "a\nb\nc\n")
        try await box.service.discardHunkDestructively(box.selection("f.txt", .unstaged), in: box.repository)
        #expect(try box.worktreeText("f.txt") == "a\nb\nc")
    }

    @Test func carriageReturnLinesStayCRLF() async throws {
        let box = try await Box("crlf")
        defer { box.remove() }
        try await box.commit(["dos.txt": "one\r\ntwo\r\n"])
        try box.write("dos.txt", "one\r\nTWO\r\n")

        try await box.service.stageHunk(box.selection("dos.txt", .unstaged), in: box.repository)

        #expect(try await box.indexText("dos.txt") == "one\r\nTWO\r\n")
    }

    @Test func whitespaceConfigDoesNotRewriteAddedLines() async throws {
        let box = try await Box("whitespace")
        defer { box.remove() }
        try await box.commit(["f.txt": "a\n"])
        try await box.git(["config", "apply.whitespace", "fix"])
        try box.write("f.txt", "a\ntrailing   \n")

        try await box.service.stageHunk(box.selection("f.txt", .unstaged), in: box.repository)

        #expect(try await box.indexText("f.txt") == "a\ntrailing   \n")
    }

    @Test func mergeInProgressOnACleanPathStillStages() async throws {
        let box = try await Box("merge-clean")
        defer { box.remove() }
        try await box.commit(["c.txt": "base\n", "f.txt": Box.twentyLines])
        try await box.git(["switch", "-q", "-c", "other"])
        try await box.commit(["c.txt": "theirs\n"])
        try await box.git(["switch", "-q", "main"])
        try await box.commit(["c.txt": "ours\n"])
        try await box.git(["merge", "-q", "other"], expectExit: 1)
        try box.write("f.txt", Box.twoEdits())

        try await box.service.stageHunk(box.selection("f.txt", .unstaged, hunk: 1), in: box.repository)

        #expect(try await box.indexText("f.txt") == Box.twoEdits(first: "line 2"))
    }
}
