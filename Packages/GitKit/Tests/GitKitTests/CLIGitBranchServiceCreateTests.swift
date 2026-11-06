import CoreKit
import Foundation
import GitKit
import Testing

/// `createBranch` against real git.
struct CLIGitBranchServiceCreateTests {
    private func currentBranch(_ sandbox: GitTestSandbox, _ repository: URL) async throws -> String {
        try await sandbox.gitOutput(["symbolic-ref", "--short", "HEAD"], in: repository)
            .trimmingCharacters(in: .newlines)
    }

    private func localBranches(_ sandbox: GitTestSandbox, _ repository: URL) async throws -> [String] {
        try await sandbox.gitOutput(["for-each-ref", "--format=%(refname:short)", "refs/heads/"], in: repository)
            .split(separator: "\n").map(String.init)
    }

    static let invalidNames = ["a..b", "-x", "@{-1}", "@", "foo.lock", "", "has space", "end/"]

    @Test(arguments: invalidNames)
    func invalidNamesAreRejected(_ name: String) async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("create")
        try await sandbox.git(["switch", "-q", "-c", "previous"], in: repository)
        try await sandbox.git(["switch", "-q", "main"], in: repository)

        await #expect(throws: GitError.invalidBranchName(name: name)) {
            try await sandbox.makeBranchService().createBranch(named: name, switchToIt: true, in: repository)
        }
        #expect(try await localBranches(sandbox, repository) == ["main", "previous"])
        #expect(try await currentBranch(sandbox, repository) == "main")
    }

    @Test func existingBranchIsRejected() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("create")

        await #expect(throws: GitError.branchAlreadyExists(name: "main")) {
            try await sandbox.makeBranchService().createBranch(named: "main", switchToIt: false, in: repository)
        }
    }

    @Test func createWithoutSwitching() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("create")

        try await sandbox.makeBranchService().createBranch(named: "feature/ü", switchToIt: false, in: repository)

        #expect(try await localBranches(sandbox, repository) == ["feature/ü", "main"])
        #expect(try await currentBranch(sandbox, repository) == "main")
        let tip = try await sandbox.gitOutput(["rev-parse", "refs/heads/feature/ü"], in: repository)
        #expect(try await tip == (sandbox.headOid(in: repository)) + "\n")
    }

    @Test func createAndSwitchCarriesChanges() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("create")
        try sandbox.write("README.md", "edited\n", in: repository)
        try sandbox.write("untracked.txt", "new\n", in: repository)

        try await sandbox.makeBranchService().createBranch(named: "work", switchToIt: true, in: repository)

        #expect(try await currentBranch(sandbox, repository) == "work")
        let changes = try await sandbox.makeService().status(at: repository).status.changes
        #expect(changes.map(\.path) == ["README.md", "untracked.txt"])
    }

    @Test func createAndSwitchOnUnbornBranch() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("unborn", commit: false)

        try await sandbox.makeBranchService().createBranch(named: "start", switchToIt: true, in: repository)

        #expect(try await currentBranch(sandbox, repository) == "start")
        #expect(try await sandbox.makeService().status(at: repository).status.branch?.head == .unborn(name: "start"))
    }

    @Test func createWithoutSwitchingOnUnbornBranchNeedsCommits() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("unborn", commit: false)

        await #expect(throws: GitError.noCommits) {
            try await sandbox.makeBranchService().createBranch(named: "start", switchToIt: false, in: repository)
        }
    }
}
