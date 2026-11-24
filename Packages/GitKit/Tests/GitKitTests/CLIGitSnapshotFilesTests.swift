import CoreKit
import Foundation
@testable import GitKit
import Testing

/// `CLIGitSnapshotService`: which untracked files a snapshot records (names, ignore rules, limits).
struct CLIGitSnapshotFilesTests {
    private typealias Text = SessionChangeText
    private static let smallLimits = GitSnapshotLimits(maxFileBytes: 10, maxUntrackedFiles: 2, maxUntrackedBytes: 15)

    @Test func namesWithSpacesUnicodeNewlinesAndGlobCharacters() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("names")
        try sandbox.write("tracked file.txt", "one\n", in: repository)
        try await sandbox.commitAll("base", in: repository)
        let service = sandbox.makeSnapshotService()
        let baseline = try await service.snapshot(of: repository)
        try sandbox.write("*.txt", "star\n", in: repository)

        try sandbox.write("tracked file.txt", "two\n", in: repository)
        try sandbox.write("folder with space/new file.txt", "a\n", in: repository)
        try sandbox.write("tiếng việt.txt", "b\n", in: repository)
        try sandbox.write("line\nbreak.txt", "c\n", in: repository)
        let changes = try await service.changes(since: baseline.tree, in: repository)

        #expect(Text.lines(changes) == [
            "A *.txt", "A folder with space/new file.txt", "A line\nbreak.txt", "A tiếng việt.txt",
            "M tracked file.txt",
        ])
    }

    @Test func ignoredFilesAreNotRecorded() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("ignored")
        try sandbox.write(".gitignore", "build/\n*.log\n", in: repository)
        try await sandbox.commitAll("ignore", in: repository)
        let service = sandbox.makeSnapshotService()
        let baseline = try await service.snapshot(of: repository)

        try sandbox.write("build/out.o", "binary\n", in: repository)
        try sandbox.write("debug.log", "log\n", in: repository)
        try sandbox.write("kept.txt", "kept\n", in: repository)
        let changes = try await service.changes(since: baseline.tree, in: repository)

        #expect(Text.lines(changes) == ["A kept.txt"])
    }

    @Test func largeUntrackedFileIsSkippedAndListed() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("large")
        let service = sandbox.makeSnapshotService(limits: Self.smallLimits)
        let baseline = try await service.snapshot(of: repository)

        try sandbox.write("big.bin", String(repeating: "x", count: 11), in: repository)
        try sandbox.write("small.txt", "small\n", in: repository)
        let changes = try await service.changes(since: baseline.tree, in: repository)

        #expect(Text.lines(changes) == ["A small.txt"])
        #expect(changes.current.excluded == [
            GitSnapshotExclusion(path: GitRepositoryPath("big.bin"), reason: .tooLarge(bytes: 11)),
        ])
    }

    @Test func largeTrackedFileIsStillRecorded() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("large")
        let service = sandbox.makeSnapshotService(limits: Self.smallLimits)
        let baseline = try await service.snapshot(of: repository)

        try sandbox.write("README.md", String(repeating: "y", count: 50), in: repository)
        let changes = try await service.changes(since: baseline.tree, in: repository)

        #expect(Text.lines(changes) == ["M README.md"])
        #expect(changes.current.excluded.isEmpty)
    }

    @Test func tooManyUntrackedFilesRefusesTheSnapshot() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("many")
        for name in ["a", "b", "c"] {
            try sandbox.write(name, "1\n", in: repository)
        }

        await #expect(throws: GitError.snapshotTooLarge(fileCount: 3, totalBytes: 6)) {
            try await sandbox.makeSnapshotService(limits: Self.smallLimits).snapshot(of: repository)
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: sandbox.snapshotTemporaryBase.path).isEmpty)
    }

    @Test func tooManyUntrackedBytesRefusesTheSnapshot() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("bytes")
        try sandbox.write("a", "123456789", in: repository)
        try sandbox.write("b", "123456789", in: repository)

        await #expect(throws: GitError.snapshotTooLarge(fileCount: 2, totalBytes: 18)) {
            try await sandbox.makeSnapshotService(limits: Self.smallLimits).snapshot(of: repository)
        }
    }

    @Test func untrackedSymlinkIsRecordedAsALink() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("links")
        let service = sandbox.makeSnapshotService()
        let baseline = try await service.snapshot(of: repository)

        try FileManager.default.createSymbolicLink(
            atPath: repository.appendingPathComponent("link").path, withDestinationPath: "README.md"
        )
        let changes = try await service.changes(since: baseline.tree, in: repository)

        #expect(Text.lines(changes) == ["A link"])
        let mode = try await sandbox.gitOutput(["ls-tree", changes.current.tree.hex, "link"], in: repository)
        #expect(mode.hasPrefix("120000 "))
    }

    /// Seeding the private index from the user's keeps a tracked file that matches `.gitignore` in the snapshot.
    @Test func trackedIgnoredFileStaysRecorded() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("tracked-ignored")
        try sandbox.write(".gitignore", "*.cfg\n", in: repository)
        try sandbox.write("app.cfg", "tracked anyway\n", in: repository)
        try await sandbox.git(["add", ".gitignore"], in: repository)
        try await sandbox.git(["add", "-f", "app.cfg"], in: repository)
        try await sandbox.git(["commit", "-q", "-m", "cfg"], in: repository)
        let service = sandbox.makeSnapshotService()

        let snapshot = try await service.snapshot(of: repository)
        let listing = try await sandbox.gitOutput(["ls-tree", "--name-only", snapshot.tree.hex], in: repository)

        #expect(listing == ".gitignore\nREADME.md\napp.cfg\n")
        try sandbox.write("app.cfg", "edited\n", in: repository)
        #expect(try await Text.lines(service.changes(since: snapshot.tree, in: repository)) == ["M app.cfg"])
    }
}
