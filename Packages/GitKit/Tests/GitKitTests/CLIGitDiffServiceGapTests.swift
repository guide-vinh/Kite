import CoreKit
import Foundation
import GitKit
import Testing

/// Real git behaviour the brief's diff rules do not cover; pinned here as evidence for the report (29A). Both
/// currently end in `.parseFailed`, as the brief's parser rules prescribe; the Lead decides whether to map them.
struct CLIGitDiffServiceGapTests {
    private func expectParseFailed(_ request: GitDiffRequest, _ sandbox: GitTestSandbox, in repository: URL) async {
        do {
            let result = try await sandbox.makeDiffService().diff(request, in: repository)
            Issue.record("expected parseFailed, got \(result)")
        } catch {
            guard case .parseFailed = error else {
                Issue.record("expected parseFailed, got \(error)")
                return
            }
        }
    }

    /// `git diff --cached -- <conflicted path>` prints `* Unmerged path <path>`, not `diff --cc`.
    @Test func stagedDiffOfConflictedPathIsNotACombinedDiff() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("gap")
        try sandbox.write("a.txt", "base\n", in: repository)
        try await sandbox.commitAll("base", in: repository)
        try await sandbox.git(["switch", "-q", "-c", "side"], in: repository)
        try sandbox.write("a.txt", "side\n", in: repository)
        try await sandbox.commitAll("side", in: repository)
        try await sandbox.git(["switch", "-q", "main"], in: repository)
        try sandbox.write("a.txt", "main\n", in: repository)
        try await sandbox.commitAll("main", in: repository)
        try await sandbox.git(["merge", "-q", "side"], in: repository, expectExit: 1)

        let raw = try await sandbox.gitOutput(["diff", "--cached", "--no-color", "--", "a.txt"], in: repository)
        #expect(raw == "* Unmerged path a.txt\n")
        await expectParseFailed(
            GitDiffRequest(path: GitRepositoryPath("a.txt"), source: .staged),
            sandbox,
            in: repository
        )
    }

    /// A file replaced by a symlink: git splits the type change into a delete section and an add section.
    @Test func typeChangeProducesTwoSections() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("gap")
        let link = try sandbox.write("l", "target\n", in: repository)
        try await sandbox.commitAll("base", in: repository)
        try FileManager.default.removeItem(at: link)
        try FileManager.default.createSymbolicLink(atPath: link.path, withDestinationPath: "README.md")

        let raw = try await sandbox.gitOutput(["diff", "--no-color", "--", "l"], in: repository)
        #expect(raw.components(separatedBy: "diff --git ").count - 1 == 2)
        await expectParseFailed(
            GitDiffRequest(path: GitRepositoryPath("l"), source: .unstaged),
            sandbox,
            in: repository
        )
    }
}
