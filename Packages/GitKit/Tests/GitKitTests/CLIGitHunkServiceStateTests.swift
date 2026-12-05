import CoreKit
import Foundation
@testable import GitKit
import Testing

/// `CLIGitHunkService` in the repository states the first matrix left open: an intent-to-add file and a rebase stopped
/// on a conflict.
struct CLIGitHunkServiceStateTests {
    private typealias Box = HunkSandbox

    @Test func stageAHunkOfAnIntentToAddFile() async throws {
        let box = try await Box("intent-to-add")
        defer { box.remove() }
        try box.write("n.txt", "a\nb\n")
        try await box.git(["add", "-N", "n.txt"])
        let selection = try await box.selection("n.txt", .unstaged)
        #expect(selection.file.change == .added)

        try await box.service.stageHunk(selection, in: box.repository)

        #expect(try await box.indexText("n.txt") == "a\nb\n")
        #expect(try await box.rawDiff(cached: false).isEmpty)
    }

    /// Its one hunk is the whole file: `git apply -R` would delete it, so the hunk discard refuses and the file stays.
    @Test func discardAHunkOfAnIntentToAddFileIsRefused() async throws {
        let box = try await Box("intent-to-add-discard")
        defer { box.remove() }
        try box.write("n.txt", "a\nb\n")
        try await box.git(["add", "-N", "n.txt"])
        let selection = try await box.selection("n.txt", .unstaged)

        await #expect(throws: GitError.hunkUnsupported(.newFile)) {
            try await box.service.discardHunkDestructively(selection, in: box.repository)
        }
        #expect(try box.worktreeText("n.txt") == "a\nb\n")
    }

    @Test func rebaseStoppedOnAConflictStagesACleanPath() async throws {
        let box = try await Box("rebase")
        defer { box.remove() }
        try await box.commit(["c.txt": "base\n", "f.txt": Box.twentyLines])
        try await box.git(["switch", "-q", "-c", "topic"])
        try await box.commit(["c.txt": "topic\n"])
        try await box.git(["switch", "-q", "main"])
        try await box.commit(["c.txt": "main\n"])
        try await box.git(["switch", "-q", "topic"])
        try await box.git(["rebase", "-q", "main"], expectExit: 1)
        try box.write("f.txt", Box.twoEdits())

        try await box.service.stageHunk(box.selection("f.txt", .unstaged, hunk: 1), in: box.repository)

        #expect(try await box.indexText("f.txt") == Box.twoEdits(first: "line 2"))
        let conflicted = try await box.selection("f.txt", .unstaged)
        var onConflict = conflicted
        onConflict.request.path = GitRepositoryPath("c.txt")
        await #expect(throws: GitError.hunkConflicted) {
            try await box.service.stageHunk(onConflict, in: box.repository)
        }
    }
}
