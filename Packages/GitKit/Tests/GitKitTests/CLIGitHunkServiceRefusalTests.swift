import CoreKit
import Foundation
@testable import GitKit
import Testing

/// `CLIGitHunkService` refusals: a stale hunk, a conflict, a submodule, binary and undecodable text, the wrong side.
/// Each leaves the index and the worktree exactly as they were.
struct CLIGitHunkServiceRefusalTests {
    private typealias Box = HunkSandbox

    @Test func hunkEditedAfterTheDiffLoadedIsStale() async throws {
        let box = try await Box("stale")
        defer { box.remove() }
        try await box.commit(["f.txt": Box.twentyLines])
        try box.write("f.txt", Box.twoEdits())
        let stage = try await box.selection("f.txt", .unstaged, hunk: 0)
        try await box.git(["add", "f.txt"])
        let unstage = try await box.selection("f.txt", .staged, hunk: 0)
        try await box.git(["reset", "-q"])
        try box.write("f.txt", Box.twoEdits(first: "EDITED AGAIN"))

        await #expect(throws: GitError.hunkStale) {
            try await box.service.discardHunkDestructively(stage, in: box.repository)
        }
        #expect(try box.worktreeText("f.txt") == Box.twoEdits(first: "EDITED AGAIN"))
        await #expect(throws: GitError.hunkStale) {
            try await box.service.unstageHunk(unstage, in: box.repository)
        }
        #expect(try await box.rawDiff(cached: true).isEmpty)
    }

    @Test func stageAfterTheIndexMovedUnderneathIsStale() async throws {
        let box = try await Box("stale-index")
        defer { box.remove() }
        try await box.commit(["f.txt": Box.twentyLines])
        try box.write("f.txt", Box.twoEdits())
        let stage = try await box.selection("f.txt", .unstaged, hunk: 0)
        try await box.git(["add", "f.txt"])

        await #expect(throws: GitError.hunkStale) {
            try await box.service.stageHunk(stage, in: box.repository)
        }
        #expect(try await box.indexText("f.txt") == Box.twoEdits())
    }

    @Test func anEditElsewhereInTheFileStillApplies() async throws {
        let box = try await Box("shifted")
        defer { box.remove() }
        try await box.commit(["f.txt": Box.twentyLines])
        try box.write("f.txt", Box.twoEdits())
        let selection = try await box.selection("f.txt", .unstaged, hunk: 1)
        try box.write("f.txt", "inserted on top\n" + Box.twoEdits())

        try await box.service.discardHunkDestructively(selection, in: box.repository)

        #expect(try box.worktreeText("f.txt") == "inserted on top\n" + Box.twoEdits(second: "line 18"))
    }

    @Test func conflictedPathIsRefused() async throws {
        let box = try await Box("conflict")
        defer { box.remove() }
        try await box.commit(["c.txt": Box.twentyLines])
        try box.write("c.txt", Box.twoEdits())
        let before = try await box.selection("c.txt", .unstaged)
        try await box.git(["switch", "-q", "-c", "other"])
        try await box.commit(["c.txt": Box.twoEdits(first: "theirs")])
        try await box.git(["switch", "-q", "main"])
        try await box.commit(["c.txt": Box.twoEdits(first: "ours")])
        try await box.git(["merge", "-q", "other"], expectExit: 1)

        await #expect(throws: GitError.hunkConflicted) {
            try await box.service.stageHunk(before, in: box.repository)
        }
        await #expect(throws: GitError.hunkConflicted) {
            try await box.service.discardHunkDestructively(before, in: box.repository)
        }
    }

    @Test func submoduleIsRefused() async throws {
        let box = try await Box("submodule")
        defer { box.remove() }
        let head = try await box.sandbox.headOid(in: box.repository)
        try await box.git(["update-index", "--add", "--cacheinfo", "160000,\(head),vendor/lib"])
        let selection = try await box.selection("vendor/lib", .staged)

        await #expect(throws: GitError.hunkUnsupported(.submodule)) {
            try await box.service.unstageHunk(selection, in: box.repository)
        }
    }

    @Test func binaryFileIsRefused() async throws {
        let box = try await Box("binary")
        defer { box.remove() }
        try box.writeBytes("b.bin", [0, 1, 2, 0])
        try await box.sandbox.commitAll("bin", in: box.repository)
        try box.writeBytes("b.bin", [0, 1, 3, 0])
        let diff = try await box.fileDiff("b.bin", .unstaged)
        #expect(diff.isBinary)
        let hunk = GitDiffHunk(oldStart: 1, oldCount: 1, newStart: 1, newCount: 1, heading: "", lines: [])
        let selection = GitHunkSelection(request: box.request("b.bin", .unstaged), file: diff, hunk: hunk)

        await #expect(throws: GitError.hunkUnsupported(.binary)) {
            try await box.service.stageHunk(selection, in: box.repository)
        }
    }

    @Test func undecodableLineIsRefused() async throws {
        let box = try await Box("latin1")
        defer { box.remove() }
        try await box.commit(["l.txt": "a\n"])
        try box.writeBytes("l.txt", Array("a\ncaf".utf8) + [0xE9, 0x0A])

        let selection = try await box.selection("l.txt", .unstaged)
        await #expect(throws: GitError.hunkUnsupported(.undecodableText)) {
            try await box.service.stageHunk(selection, in: box.repository)
        }
        #expect(try await box.rawDiff(cached: true).isEmpty)
    }

    @Test func wrongSideIsRefused() async throws {
        let box = try await Box("side")
        defer { box.remove() }
        try await box.commit(["f.txt": "a\n"])
        try box.write("f.txt", "b\n")
        let unstaged = try await box.selection("f.txt", .unstaged)

        await #expect(throws: GitError.hunkUnsupported(.wrongSide)) {
            try await box.service.unstageHunk(unstaged, in: box.repository)
        }
        var untracked = unstaged
        untracked.request.source = .untracked
        await #expect(throws: GitError.hunkUnsupported(.wrongSide)) {
            try await box.service.discardHunkDestructively(untracked, in: box.repository)
        }
    }

    @Test func applyArgumentsNeverRunHooksAndAreExact() {
        let full = GitCommandRunner.arguments(
            CLIGitHunkService.subcommand,
            CLIGitHunkService.arguments(direction: .reverse, toIndex: true, check: true),
            literalPathspecs: false
        )
        #expect(full == [
            "-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null", "apply", "--check", "--cached", "-R",
            "--whitespace=nowarn", "--no-ignore-whitespace", "-",
        ])
        #expect(CLIGitHunkService.arguments(direction: .reverse, toIndex: false, check: false) == [
            "-R", "--whitespace=nowarn", "--no-ignore-whitespace", "-",
        ])
    }
}
