import CoreKit
import Foundation
import GitKit
import Testing

/// `CLIGitBranchService.branches(in:)` against real git.
struct CLIGitBranchServiceListTests {
    /// A commit with a fixed committer date (seconds since 1970).
    private func commit(
        _ sandbox: GitTestSandbox,
        _ message: String,
        at seconds: Int,
        in repository: URL
    ) async throws {
        try sandbox.write("\(message).txt", "\(message)\n", in: repository)
        try await sandbox.git(["add", "-A"], in: repository)
        try await sandbox.git(
            ["commit", "-q", "-m", message], in: repository,
            extraEnvironment: ["GIT_COMMITTER_DATE": "@\(seconds) +0000", "GIT_AUTHOR_DATE": "@\(seconds) +0000"]
        )
    }

    @Test func orderedByCommitterDateWithCurrentAndUpstream() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("list", commit: false)
        try await commit(sandbox, "base", at: 1_700_000_000, in: repository)
        try await sandbox.git(["switch", "-q", "-c", "older"], in: repository)
        try await commit(sandbox, "older work", at: 1_700_000_100, in: repository)
        try await sandbox.git(["switch", "-q", "-c", "tính-năng"], in: repository)
        try await commit(sandbox, "newest ü", at: 1_700_000_300, in: repository)
        try await sandbox.git(["switch", "-q", "main"], in: repository)
        try await sandbox.git(["branch", "-q", "-u", "older"], in: repository)

        let branches = try await sandbox.makeBranchService().branches(in: repository)

        #expect(branches.map(\.name) == ["tính-năng", "older", "main"])
        #expect(branches.map(\.isCurrent) == [false, false, true])
        #expect(branches.map(\.upstream) == [nil, nil, "older"])
        #expect(branches.map(\.lastCommitDate) == [1_700_000_300, 1_700_000_100, 1_700_000_000].map {
            Date(timeIntervalSince1970: TimeInterval($0))
        })
        #expect(branches.map(\.subject) == ["newest ü", "older work", "base"])
        let mainOid = try await sandbox.headOid(in: repository)
        let mainShort = try #require(branches.last?.shortOID)
        #expect(mainShort.count >= 4)
        #expect(mainOid.hasPrefix(mainShort))
    }

    @Test func detachedHeadHasNoCurrentBranch() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("detached")
        try await sandbox.git(["switch", "-q", "--detach", "HEAD"], in: repository)

        let branches = try await sandbox.makeBranchService().branches(in: repository)

        #expect(branches.map(\.name) == ["main"])
        #expect(branches.map(\.isCurrent) == [false])
    }

    @Test func noCommitsYetIsEmpty() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("unborn", commit: false)

        #expect(try await sandbox.makeBranchService().branches(in: repository).isEmpty)
    }

    @Test func subfolderAndNonRepository() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("sub")
        let folder = try sandbox.makeDirectory("inner", in: repository)
        #expect(try await sandbox.makeBranchService().branches(in: folder).map(\.name) == ["main"])

        let plain = try sandbox.makeDirectory("plain")
        await #expect(throws: GitError.notARepository) {
            try await sandbox.makeBranchService().branches(in: plain)
        }
    }
}
