import CoreKit
import Foundation
@testable import GitKit
import Testing

/// Taking snapshots and listing session changes leaves the user's index, worktree, refs and stash exactly as they
/// were, and removes its temporary index folder.
struct CLIGitSnapshotUserStateTests {
    /// Everything of the user's repository state a snapshot must not change.
    private struct UserState: Equatable {
        let index: Data
        let status: String
        let refs: String
        let stashes: String
        let worktree: [String: Data]
    }

    /// Observing never refreshes the index (no optional locks), so the observation itself changes nothing.
    private static let observeEnvironment = ["GIT_OPTIONAL_LOCKS": "0"]

    private func state(_ sandbox: GitTestSandbox, of repository: URL) async throws -> UserState {
        let index = try Data(contentsOf: repository.appendingPathComponent(".git/index"))
        let run = { (arguments: [String]) async throws -> String in
            let result = try await sandbox.git(arguments, in: repository, extraEnvironment: Self.observeEnvironment)
            return String(decoding: result.standardOutput, as: UTF8.self)
        }
        return try await UserState(
            index: index,
            status: run(["status", "--porcelain=v2", "-z", "--branch", "--untracked-files=all"]),
            refs: run(["for-each-ref"]),
            stashes: run(["stash", "list"]),
            worktree: worktreeFiles(repository)
        )
    }

    private func worktreeFiles(_ repository: URL) throws -> [String: Data] {
        let files = FileManager.default
        var contents: [String: Data] = [:]
        for case let path as String in files.enumerator(atPath: repository.path) ?? NSEnumerator() {
            guard path != ".git", !path.hasPrefix(".git/") else { continue }
            let url = repository.appendingPathComponent(path)
            var isDirectory: ObjCBool = false
            if files.fileExists(atPath: url.path, isDirectory: &isDirectory), !isDirectory.boolValue {
                contents[path] = try Data(contentsOf: url)
            }
        }
        return contents
    }

    @Test func userStateIsUnchangedAndTheTemporaryFolderIsGone() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("state")
        try sandbox.write("a.txt", "a\n", in: repository)
        try sandbox.write("b.txt", "b\n", in: repository)
        try await sandbox.commitAll("base", in: repository)
        try sandbox.write("a.txt", "stashed\n", in: repository)
        try await sandbox.git(["stash", "push", "-q"], in: repository)
        try sandbox.write("a.txt", "a staged\n", in: repository)
        try await sandbox.git(["add", "a.txt"], in: repository)
        try sandbox.write("a.txt", "a staged then edited\n", in: repository)
        try FileManager.default.removeItem(at: repository.appendingPathComponent("b.txt"))
        try sandbox.write("untracked dir/new.txt", "new\n", in: repository)
        let before = try await state(sandbox, of: repository)

        let service = sandbox.makeSnapshotService()
        let baseline = try await service.snapshot(of: repository)
        _ = try await service.changes(since: baseline.tree, in: repository)

        #expect(try await state(sandbox, of: repository) == before)
        let leftovers = try FileManager.default.contentsOfDirectory(atPath: sandbox.snapshotTemporaryBase.path)
        #expect(leftovers.isEmpty)
    }

    @Test func temporaryFolderIsRemovedWhenGitAddFails() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("state")
        let unreadable = try sandbox.write("README.md", "changed, then unreadable\n", in: repository)
        let files = FileManager.default
        try files.setAttributes([.posixPermissions: 0], ofItemAtPath: unreadable.path)
        defer {
            // `try?`: restoring the mode only lets the sandbox be removed; a failure must not mask the test result.
            try? files.setAttributes([.posixPermissions: 0o644], ofItemAtPath: unreadable.path)
        }

        await #expect(throws: GitError.self) {
            try await sandbox.makeSnapshotService().snapshot(of: repository)
        }
        let leftovers = try FileManager.default.contentsOfDirectory(atPath: sandbox.snapshotTemporaryBase.path)
        #expect(leftovers.isEmpty)
    }
}
