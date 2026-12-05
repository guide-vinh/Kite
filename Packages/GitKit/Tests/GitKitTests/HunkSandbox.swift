import CoreKit
import Foundation
@testable import GitKit
import Testing

/// Helpers for the hunk service tests: read a side's diff from real git and pick one hunk of it.
struct HunkSandbox {
    let sandbox: GitTestSandbox
    let repository: URL

    init(_ name: String, commit: Bool = true) async throws {
        sandbox = try GitTestSandbox()
        repository = try await sandbox.makeRepository(name, commit: commit)
    }

    var service: CLIGitHunkService {
        sandbox.makeHunkService()
    }

    func remove() {
        sandbox.remove()
    }

    func write(_ path: String, _ contents: String) throws {
        try sandbox.write(path, contents, in: repository)
    }

    func writeBytes(_ path: String, _ bytes: [UInt8]) throws {
        try Data(bytes).write(to: repository.appendingPathComponent(path, isDirectory: false))
    }

    func git(_ arguments: [String], expectExit: Int32 = 0) async throws {
        try await sandbox.git(arguments, in: repository, expectExit: expectExit)
    }

    func commit(_ files: [String: String]) async throws {
        for (path, contents) in files {
            try write(path, contents)
        }
        try await sandbox.commitAll("base", in: repository)
    }

    /// The parsed diff of `path` on `source` (`original`: a staged rename's source).
    func fileDiff(_ path: String, _ source: GitDiffSource, original: String? = nil) async throws -> GitFileDiff {
        let request = request(path, source, original: original)
        guard case let .diff(diff) = try await sandbox.makeDiffService().diff(request, in: repository) else {
            throw GitError.parseFailed(detail: "expected a diff of \(path)")
        }
        return diff
    }

    func request(_ path: String, _ source: GitDiffSource, original: String? = nil) -> GitDiffRequest {
        GitDiffRequest(
            path: GitRepositoryPath(path),
            originalPath: original.map { GitRepositoryPath($0) },
            source: source
        )
    }

    /// Hunk `index` of `path`'s diff on `source`, ready for the service.
    func selection(
        _ path: String,
        _ source: GitDiffSource,
        hunk index: Int = 0,
        original: String? = nil
    ) async throws -> GitHunkSelection {
        let diff = try await fileDiff(path, source, original: original)
        let hunk = try #require(diff.hunks.indices.contains(index) ? diff.hunks[index] : nil, "no hunk \(index)")
        return GitHunkSelection(request: request(path, source, original: original), file: diff, hunk: hunk)
    }

    /// The index's copy of `path` (`git show :0:<path>`), as text.
    func indexText(_ path: String) async throws -> String {
        try await sandbox.gitOutput(["show", ":0:" + path], in: repository)
    }

    func worktreeText(_ path: String) throws -> String {
        try String(contentsOf: repository.appendingPathComponent(path, isDirectory: false), encoding: .utf8)
    }

    /// The raw patch git prints for one side (`--cached`: the staged one), for "nothing changed" asserts.
    func rawDiff(cached: Bool) async throws -> String {
        try await sandbox.gitOutput(["diff", "--no-color"] + (cached ? ["--cached"] : []), in: repository)
    }

    /// Twenty numbered lines: far enough apart that edits at lines 2 and 18 make two hunks.
    static let twentyLines = (1 ... 20).map { "line \($0)\n" }.joined()

    /// `twentyLines` with lines 2 and 18 replaced.
    static func twoEdits(first: String = "EDIT 2", second: String = "EDIT 18") -> String {
        (1 ... 20).map { $0 == 2 ? first + "\n" : $0 == 18 ? second + "\n" : "line \($0)\n" }.joined()
    }
}
