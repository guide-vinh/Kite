import CoreKit
import Foundation
@testable import GitKit
import Testing

/// `CLIGitDiffService` with `GitDiffSource.trees` between two real snapshots.
struct CLIGitDiffTreesTests {
    private typealias Fixture = DiffFixture

    private struct Snapshots {
        let repository: URL
        let old: GitTreeID
        let new: GitTreeID

        func request(_ path: String, original: String? = nil) -> GitDiffRequest {
            GitDiffRequest(
                path: GitRepositoryPath(path), originalPath: original.map { GitRepositoryPath($0) },
                source: .trees(old: old, new: new)
            )
        }
    }

    /// Base: `f.txt` (two lines), `gone.txt` and a 20-line `old.txt` committed; then `f.txt` edited, `gone.txt`
    /// deleted, `old.txt` renamed to `renamed.txt` and `new.txt` created untracked after the baseline snapshot.
    private func snapshots(_ sandbox: GitTestSandbox) async throws -> Snapshots {
        let repository = try await sandbox.makeRepository("trees")
        try sandbox.write("f.txt", "one\ntwo\n", in: repository)
        try sandbox.write("gone.txt", "bye\n", in: repository)
        try sandbox.write("old.txt", (1 ... 20).map { "line \($0)\n" }.joined(), in: repository)
        try await sandbox.commitAll("base", in: repository)
        let service = sandbox.makeSnapshotService()
        let old = try await service.snapshot(of: repository).tree
        try sandbox.write("f.txt", "one\nTWO\n", in: repository)
        try FileManager.default.removeItem(at: repository.appendingPathComponent("gone.txt"))
        try FileManager.default.moveItem(
            at: repository.appendingPathComponent("old.txt"), to: repository.appendingPathComponent("renamed.txt")
        )
        try sandbox.write("new.txt", "fresh\n", in: repository)
        let new = try await service.snapshot(of: repository).tree
        return Snapshots(repository: repository, old: old, new: new)
    }

    private func fileDiff(_ result: GitDiffResult) throws -> GitFileDiff {
        guard case let .diff(diff) = result else {
            throw GitError.parseFailed(detail: "expected a diff, got \(result)")
        }
        return diff
    }

    @Test func modifiedFile() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let snapshots = try await snapshots(sandbox)
        let service = sandbox.makeDiffService()

        let diff = try await fileDiff(service.diff(snapshots.request("f.txt"), in: snapshots.repository))

        #expect(diff.change == .modified)
        #expect(diff.hunks.flatMap(\.lines) == [
            Fixture.context("one", 1, 1), Fixture.deletion("two", 2), Fixture.addition("TWO", 2),
        ])
    }

    @Test func untrackedThenAddedFileAndDeletedFile() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let snapshots = try await snapshots(sandbox)
        let service = sandbox.makeDiffService()

        let added = try await fileDiff(service.diff(snapshots.request("new.txt"), in: snapshots.repository))
        let deleted = try await fileDiff(service.diff(snapshots.request("gone.txt"), in: snapshots.repository))

        #expect(added.change == .added)
        #expect(added.hunks.flatMap(\.lines) == [Fixture.addition("fresh", 1)])
        #expect(deleted.change == .deleted)
        #expect(deleted.hunks.flatMap(\.lines) == [Fixture.deletion("bye", 1)])
    }

    @Test func renamedFileWithItsOriginalPath() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let snapshots = try await snapshots(sandbox)
        let request = snapshots.request("renamed.txt", original: "old.txt")

        let diff = try await fileDiff(sandbox.makeDiffService().diff(request, in: snapshots.repository))

        #expect(diff.change == .renamed)
        #expect(diff.similarity == 100)
        #expect(diff.hunks.isEmpty)
    }

    @Test func sizesOfBothSides() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let snapshots = try await snapshots(sandbox)
        let service = sandbox.makeDiffService()
        let root = snapshots.repository

        #expect(try await service.sizes(snapshots.request("f.txt"), in: root) == GitDiffSizes(old: 8, new: 8))
        #expect(try await service.sizes(snapshots.request("new.txt"), in: root) == GitDiffSizes(old: nil, new: 6))
        #expect(try await service.sizes(snapshots.request("gone.txt"), in: root) == GitDiffSizes(old: 4, new: nil))
        let renamed = snapshots.request("renamed.txt", original: "old.txt")
        let renamedSizes = try await service.sizes(renamed, in: root)
        #expect(renamedSizes.old == renamedSizes.new)
        #expect(renamedSizes.old != nil)
    }
}
