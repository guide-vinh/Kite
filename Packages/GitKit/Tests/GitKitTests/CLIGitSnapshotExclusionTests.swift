import CoreKit
import Foundation
@testable import GitKit
import Testing

/// Every untracked path a session snapshot leaves out is reported with its reason (G2-B scope addition, FR-GIT-22):
/// real temp repositories for a nested repository and a too-large file; the selection alone for a FIFO and for a
/// path that vanished between the listing and the size check.
///
/// A FIFO in the worktree never reaches the selection: `git ls-files --others` does not list special files (git
/// tracks no content for them), so the real-repository case checks that it is neither recorded nor reported, and
/// the selection test checks the reason it would get if a git version listed it.
struct CLIGitSnapshotExclusionTests {
    private static let smallLimits = GitSnapshotLimits(maxFileBytes: 10, maxUntrackedFiles: 5, maxUntrackedBytes: 50)

    @Test func aNestedRepositoryAFIFOAndALargeFileAreEachReported() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("outer")
        let service = sandbox.makeSnapshotService(limits: Self.smallLimits)
        let baseline = try await service.snapshot(of: repository)

        let nested = try sandbox.makeDirectory("inner", in: repository)
        try await sandbox.git(["init", "-q", "-b", "main"], in: nested)
        try sandbox.write("file.txt", "inner\n", in: nested)
        try await sandbox.commitAll("inner", in: nested)
        let fifo = repository.appendingPathComponent("pipe", isDirectory: false)
        #expect(mkfifo(fifo.path, S_IRUSR | S_IWUSR) == 0)
        try sandbox.write("big.bin", String(repeating: "x", count: 11), in: repository)
        try sandbox.write("small.txt", "small\n", in: repository)
        let changes = try await service.changes(since: baseline.tree, in: repository)

        #expect(SessionChangeText.lines(changes) == ["A small.txt"])
        let excluded = Dictionary(uniqueKeysWithValues: changes.current.excluded.map { ($0.path, $0.reason) })
        #expect(excluded == [
            GitRepositoryPath("inner/"): .nestedRepository,
            GitRepositoryPath("big.bin"): .tooLarge(bytes: 11),
        ], "git does not list the FIFO at all")
    }

    @Test func aFIFOThroughTheSelectionIsNotARegularFile() throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let folder = try sandbox.makeDirectory("fifo")
        #expect(mkfifo(folder.appendingPathComponent("pipe").path, S_IRUSR | S_IWUSR) == 0)
        try sandbox.write("small.txt", "small\n", in: folder)
        let selection = try UntrackedSnapshotSelection.select(
            [GitRepositoryPath("pipe"), GitRepositoryPath("small.txt")], in: folder, limits: Self.smallLimits
        )
        #expect(selection.included == [GitRepositoryPath("small.txt")])
        #expect(selection.excluded == [GitSnapshotExclusion(path: GitRepositoryPath("pipe"), reason: .notARegularFile)])
    }

    @Test func aPathGoneBeforeTheSizeCheckIsVanished() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let selection = try UntrackedSnapshotSelection.select(
            [GitRepositoryPath("gone.txt"), GitRepositoryPath("gone/deeper.txt")], in: folder,
            limits: Self.smallLimits
        )
        #expect(selection.included.isEmpty)
        #expect(selection.excluded == [
            GitSnapshotExclusion(path: GitRepositoryPath("gone.txt"), reason: .vanished),
            GitSnapshotExclusion(path: GitRepositoryPath("gone/deeper.txt"), reason: .vanished),
        ])
    }

    @Test func aDirectoryEntryIsANestedRepositoryWithoutAnLstat() {
        let probe = UntrackedSnapshotSelection.probe(GitRepositoryPath("vendor/"), rootBytes: [], maxFileBytes: 1)
        #expect(probe == .excluded(.nestedRepository))
    }
}
