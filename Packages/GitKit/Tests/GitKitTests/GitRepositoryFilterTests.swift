import CoreKit
import Foundation
@testable import GitKit
import Testing

/// SECFIX 1: a folder's own `.git/config` names filter drivers, a textconv and an external diff that would write a
/// marker file; Kite's status, diff view and session snapshot must not run any of them (real git, temp repositories).
/// Each test first shows, with plain git, that the setup does run the command — so a passing test is not vacuous.
struct GitRepositoryFilterTests {
    /// A committed `f.txt` whose `.gitattributes` names the driver `evil` for every file.
    private struct Fixture {
        let sandbox: GitTestSandbox
        let repository: URL
        let marker: URL

        init(sandbox: GitTestSandbox, repository: URL, marker: URL) {
            self.sandbox = sandbox
            self.repository = repository
            self.marker = marker
        }

        init(_ sandbox: GitTestSandbox, name: String = "filters") async throws {
            self.sandbox = sandbox
            repository = try await sandbox.makeRepository(name)
            marker = sandbox.directory.appendingPathComponent("\(name)-ran")
            try sandbox.write(".gitattributes", "* filter=evil diff=evil\n", in: repository)
            try sandbox.write("f.txt", "abc\n", in: repository)
            try await sandbox.commitAll("attributes", in: repository)
            let touch = "sh -c 'touch \(marker.path); cat'"
            for (key, value) in [
                ("filter.evil.clean", touch), ("filter.evil.smudge", touch), ("filter.evil.required", "true"),
                ("diff.evil.textconv", "sh -c 'touch \(marker.path); cat \"$0\"'"),
                ("diff.external", "sh -c 'touch \(marker.path)'"),
            ] {
                try await sandbox.git(["config", key, value], in: repository)
            }
        }

        var ran: Bool {
            FileManager.default.fileExists(atPath: marker.path)
        }

        /// Same size, new content and a new mtime: git must hash the file again (through the clean filter).
        func makeStatDirty(_ content: String = "xyz\n", seconds: TimeInterval) throws {
            let file = try sandbox.write("f.txt", content, in: repository)
            try FileManager.default.setAttributes(
                [.modificationDate: Date(timeIntervalSinceNow: seconds)], ofItemAtPath: file.path
            )
        }

        func clearMarker() throws {
            if ran {
                try FileManager.default.removeItem(at: marker)
            }
        }

        /// Plain git (no Kite overrides) runs the repository's filter on this status.
        func requireControlRuns() async throws {
            try makeStatDirty(seconds: -100)
            _ = try await sandbox.gitResult(["status", "--porcelain"], in: repository)
            try #require(ran, "the setup must run the filter under plain git")
            try clearMarker()
            try makeStatDirty("uvw\n", seconds: -50)
        }
    }

    @Test func statusDoesNotRunRepositoryFilters() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let fixture = try await Fixture(sandbox)
        try await fixture.requireControlRuns()

        let status = try await sandbox.makeService().status(at: fixture.repository)

        #expect(status.status.changes.map(\.repositoryPath) == [GitRepositoryPath("f.txt")])
        #expect(!fixture.ran, "Kite's status ran the repository's filter")
    }

    @Test func diffViewDoesNotRunFiltersTextconvOrExternalDiff() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let fixture = try await Fixture(sandbox)
        try await fixture.requireControlRuns()
        try sandbox.write("new.txt", "new\n", in: fixture.repository)
        let service = sandbox.makeDiffService()

        _ = try await service.diff(
            GitDiffRequest(path: GitRepositoryPath("f.txt"), source: .unstaged), in: fixture.repository
        )
        _ = try await service.diff(
            GitDiffRequest(path: GitRepositoryPath("new.txt"), source: .untracked), in: fixture.repository
        )

        #expect(!fixture.ran, "Kite's diff ran a command the repository configures")
    }

    @Test func snapshotDoesNotRunRepositoryFilters() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let fixture = try await Fixture(sandbox)
        try await fixture.requireControlRuns()
        try sandbox.write("new.txt", "new\n", in: fixture.repository)
        let service = sandbox.makeSnapshotService()

        let baseline = try await service.snapshot(of: fixture.repository)
        try fixture.makeStatDirty("rst\n", seconds: -10)
        let changes = try await service.changes(since: baseline.tree, in: fixture.repository)

        #expect(changes.changes.map(\.path) == [GitRepositoryPath("f.txt")])
        #expect(!fixture.ran, "Kite's snapshot ran the repository's filter")
    }

    /// `git status` runs git inside each populated submodule with the submodule's own config.
    @Test func statusDoesNotRunASubmodulesFilters() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let library = try await Fixture(sandbox, name: "library")
        let superproject = try await sandbox.makeRepository("superproject")
        try await sandbox.git(
            ["-c", "protocol.file.allow=always", "submodule", "add", "-q", library.repository.path, "lib"],
            in: superproject
        )
        try await sandbox.git(["commit", "-q", "-m", "submodule"], in: superproject)
        let submodule = superproject.appendingPathComponent("lib", isDirectory: true)
        let touch = "sh -c 'touch \(library.marker.path); cat'"
        try await sandbox.git(["config", "filter.evil.clean", touch], in: submodule)
        let inner = Fixture(sandbox: sandbox, repository: submodule, marker: library.marker)
        try library.clearMarker()
        try await inner.requireControlRuns()

        _ = try await sandbox.makeService().status(at: superproject)

        #expect(!library.ran, "Kite's status ran a submodule's filter")
    }

    /// A driver from the user's own global config (e.g. Git LFS) keeps working.
    @Test func globalFiltersStillRun() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let fixture = try await Fixture(sandbox)
        for key in ["filter.evil.clean", "filter.evil.smudge", "filter.evil.required"] {
            try await sandbox.git(["config", "--unset", key], in: fixture.repository)
        }
        let global = try #require(sandbox.environment.variables["GIT_CONFIG_GLOBAL"])
        try await sandbox.git(
            ["config", "--file", global, "filter.evil.clean", "sh -c 'touch \(fixture.marker.path); cat'"],
            in: fixture.repository
        )
        try fixture.makeStatDirty(seconds: -100)

        _ = try await sandbox.makeService().status(at: fixture.repository)

        #expect(fixture.ran, "the user's global filter must still apply")
    }
}
