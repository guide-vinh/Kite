import CoreKit
import Foundation
import GitKit
import Testing

/// Merge/rebase in progress, non-repositories and submodules, against real git.
struct CLIGitServiceStateTests {
    private let conflict = GitFileChange.make("a.txt", .updatedButUnmerged, .updatedButUnmerged, kind: .unmerged)

    /// `main` and `feature` both change the same line of `a.txt`; HEAD is left on `branchToCheckOut`.
    private func makeDivergedRepository(_ sandbox: GitTestSandbox, checkOut branchToCheckOut: String) async throws
        -> URL
    {
        let repository = try await sandbox.makeRepository("diverged")
        try sandbox.write("a.txt", "base\n", in: repository)
        try await sandbox.commitAll("base", in: repository)
        try await sandbox.git(["checkout", "-q", "-b", "feature"], in: repository)
        try sandbox.write("a.txt", "feature\n", in: repository)
        try await sandbox.commitAll("feature", in: repository)
        try await sandbox.git(["checkout", "-q", "main"], in: repository)
        try sandbox.write("a.txt", "main\n", in: repository)
        try await sandbox.commitAll("main", in: repository)
        try await sandbox.git(["checkout", "-q", branchToCheckOut], in: repository)
        return repository
    }

    @Test func mergeConflictIsMergingAndConflicted() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeDivergedRepository(sandbox, checkOut: "main")
        try await sandbox.git(["merge", "-q", "feature"], in: repository, expectExit: 1)

        let result = try await sandbox.makeService().status(at: repository)

        #expect(result.operation == .merging)
        #expect(result.status.changes == [conflict])
        #expect(result.status.conflicted == [conflict])
        #expect(result.status.staged.isEmpty)
    }

    @Test func stoppedRebaseIsRebasing() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeDivergedRepository(sandbox, checkOut: "feature")
        try await sandbox.git(["rebase", "-q", "main"], in: repository, expectExit: 1)

        let result = try await sandbox.makeService().status(at: repository)

        #expect(result.operation == .rebasing)
        #expect(result.status.conflicted == [conflict])
        let mainOid = try await sandbox.git(["rev-parse", "main"], in: repository)
        let oid = String(decoding: mainOid.standardOutput, as: UTF8.self).trimmingCharacters(in: .newlines)
        #expect(result.status.branch?.head == .detached(oid: oid))
    }

    @Test func folderOutsideAnyRepositoryIsNotARepository() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let folder = try sandbox.makeDirectory("plain")

        await #expect(throws: GitError.notARepository) {
            try await sandbox.makeService().status(at: folder)
        }
    }

    @Test func modifiedSubmoduleIsFlagged() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let library = try await sandbox.makeRepository("library")
        let app = try await sandbox.makeRepository("app")
        try await sandbox.git(
            ["-c", "protocol.file.allow=always", "submodule", "add", "-q", library.path, "sub"], in: app
        )
        try await sandbox.commitAll("add submodule", in: app)
        try sandbox.write("README.md", "changed inside the submodule\n", in: app.appendingPathComponent("sub"))

        let result = try await sandbox.makeService().status(at: app)

        #expect(result.status.changes == [.make("sub", .unmodified, .modified, isSubmodule: true)])
        #expect(result.operation == .none)
    }
}
