import CoreKit
import Foundation
import GitKit
import Testing

/// `lastCommit`, `isIdentityConfigured` and `pendingMergeMessage` against real git.
struct CLIGitCommitServiceQueryTests {
    private func commit(
        _ message: String,
        _ sandbox: GitTestSandbox,
        _ repository: URL
    ) async throws -> GitCommitResult {
        try "\(message)\n".write(to: repository.appendingPathComponent("file.txt"), atomically: true, encoding: .utf8)
        try await sandbox.git(["add", "."], in: repository)
        return try await sandbox.makeCommitService().commit(message: message, amend: false, in: repository)
    }

    /// `main` and `other` changed `c.txt` differently, and the merge stopped on it.
    private func conflictedMerge(_ sandbox: GitTestSandbox, _ repository: URL) async throws {
        let file = repository.appendingPathComponent("c.txt")
        try "base\n".write(to: file, atomically: true, encoding: .utf8)
        try await sandbox.git(["add", "."], in: repository)
        try await sandbox.git(["commit", "--quiet", "-m", "base"], in: repository)
        try await sandbox.git(["switch", "--quiet", "--create", "other"], in: repository)
        try "other\n".write(to: file, atomically: true, encoding: .utf8)
        try await sandbox.git(["commit", "--quiet", "-am", "other"], in: repository)
        try await sandbox.git(["switch", "--quiet", "-"], in: repository)
        try "main\n".write(to: file, atomically: true, encoding: .utf8)
        try await sandbox.git(["commit", "--quiet", "-am", "main"], in: repository)
        try await sandbox.git(["merge", "--quiet", "other"], in: repository, expectExit: 1)
    }

    // MARK: lastCommit

    @Test func lastCommitReadsAMultiLineUnicodeMessage() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("commit")
        let message = "Tiêu đề 🪁\n\nThân dòng một\n\n  dòng hai"
        let result = try await commit(message, sandbox, repository)

        let last = try #require(try await sandbox.makeCommitService().lastCommit(in: repository))

        #expect(last.oid == result.oid)
        #expect(result.oid.hasPrefix(last.shortOID))
        #expect(last.shortOID.count < last.oid.count)
        #expect(last.subject == "Tiêu đề 🪁")
        #expect(last.message == message)
    }

    @Test func lastCommitIsNilOnAnUnbornBranch() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("unborn", commit: false)
        #expect(try await sandbox.makeCommitService().lastCommit(in: repository) == nil)
    }

    @Test func lastCommitIgnoresTheUsersLogConfig() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("commit")
        _ = try await commit("subject", sandbox, repository)
        try await sandbox.git(["config", "log.showSignature", "true"], in: repository)
        try await sandbox.git(["config", "format.pretty", "oneline"], in: repository)
        try await sandbox.git(["config", "color.ui", "always"], in: repository)
        #expect(try await sandbox.makeCommitService().lastCommit(in: repository)?.subject == "subject")
    }

    @Test func lastCommitOutsideARepository() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        await #expect(throws: GitError.notARepository) {
            _ = try await sandbox.makeCommitService().lastCommit(in: sandbox.realDirectory)
        }
    }

    // MARK: isIdentityConfigured

    @Test func anIsolatedRepositoryWithoutConfigHasNoIdentity() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("identity", commit: false)
        try await sandbox.git(["config", "user.useConfigOnly", "true"], in: repository)
        let service = sandbox.makeCommitServiceWithoutIdentity()
        #expect(try await service.isIdentityConfigured(in: repository) == false)
        try await sandbox.git(["config", "user.name", "Someone"], in: repository)
        try await sandbox.git(["config", "user.email", "someone@kite.invalid"], in: repository)
        #expect(try await service.isIdentityConfigured(in: repository))
    }

    /// The environment names a committer only: `git var GIT_COMMITTER_IDENT` passes and `git commit` still fails.
    @Test func theAuthorCanBeMissingAlone() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("identity", commit: false)
        try await sandbox.git(["config", "user.useConfigOnly", "true"], in: repository)
        let service = sandbox.makeCommitServiceWithoutIdentity(keeping: ["GIT_COMMITTER_NAME", "GIT_COMMITTER_EMAIL"])
        #expect(try await service.isIdentityConfigured(in: repository) == false)
    }

    // MARK: pendingMergeMessage

    @Test func noMergeNoMessage() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("commit")
        #expect(try await sandbox.makeCommitService().pendingMergeMessage(in: repository) == nil)
    }

    @Test func theConflictsBlockIsGone() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("commit")
        try await conflictedMerge(sandbox, repository)
        let raw = try String(contentsOf: repository.appendingPathComponent(".git/MERGE_MSG"), encoding: .utf8)
        #expect(raw.contains("# Conflicts:"), "the fixture must really carry comment lines")
        let message = try await sandbox.makeCommitService().pendingMergeMessage(in: repository)
        #expect(message == "Merge branch 'other'")
    }

    @Test(arguments: [";", "auto"])
    func theCommentCharacterComesFromTheRepository(commentChar: String) async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("commit")
        try await sandbox.git(["config", "core.commentChar", commentChar], in: repository)
        try await conflictedMerge(sandbox, repository)
        let message = try await sandbox.makeCommitService().pendingMergeMessage(in: repository)
        #expect(message == "Merge branch 'other'")
    }

    @Test func aLinkedWorktreeHasItsOwnFile() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("commit")
        let linked = sandbox.realDirectory.appendingPathComponent("linked", isDirectory: true)
        try await sandbox.git(["worktree", "add", "--quiet", "-b", "linked", linked.path], in: repository)
        try await conflictedMerge(sandbox, linked)
        let service = sandbox.makeCommitService()
        #expect(try await service.pendingMergeMessage(in: linked) == "Merge branch 'other' into linked")
        #expect(try await service.pendingMergeMessage(in: repository) == nil)
    }
}
