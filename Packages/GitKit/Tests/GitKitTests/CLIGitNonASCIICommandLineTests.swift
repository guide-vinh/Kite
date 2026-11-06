import CoreKit
import Foundation
import GitKit
import Testing

/// Non-ASCII (precomposed, NFC) file and branch names that go to git as command-line arguments, against real git.
/// Foundation may hand argv to git decomposed (NFD); these pin that the services still find the same file / ref.
struct CLIGitNonASCIICommandLineTests {
    private typealias Fixture = DiffFixture
    /// `tệp mới.txt`, spelled with precomposed scalars so the source file's normalization cannot matter.
    static let fileName = "t\u{1EC7}p m\u{1EDB}i.txt"
    /// `tính-năng`, precomposed.
    static let branchName = "t\u{00ED}nh-n\u{0103}ng"

    private func lines(_ result: GitDiffResult) throws -> [GitDiffLine] {
        guard case let .diff(diff) = result else {
            throw GitError.parseFailed(detail: "expected a diff, got \(result)")
        }
        return diff.hunks.flatMap(\.lines)
    }

    @Test func diffOfNonASCIIPathOnEverySide() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("unicode")
        try sandbox.write(Self.fileName, "a\n", in: repository)
        try await sandbox.commitAll("base", in: repository)
        try sandbox.write(Self.fileName, "b\n", in: repository)
        try await sandbox.git(["add", "--", Self.fileName], in: repository)
        try sandbox.write(Self.fileName, "c\n", in: repository)
        try sandbox.write("m\u{1EDB}i/" + Self.fileName, "new\n", in: repository)
        let service = sandbox.makeDiffService()
        let path = GitRepositoryPath(Self.fileName)

        let staged = try await lines(service.diff(GitDiffRequest(path: path, source: .staged), in: repository))
        let unstaged = try await lines(service.diff(GitDiffRequest(path: path, source: .unstaged), in: repository))
        let untracked = try await lines(service.diff(
            GitDiffRequest(path: GitRepositoryPath("m\u{1EDB}i/" + Self.fileName), source: .untracked),
            in: repository
        ))

        #expect(staged == [Fixture.deletion("a", 1), Fixture.addition("b", 1)])
        #expect(unstaged == [Fixture.deletion("b", 1), Fixture.addition("c", 1)])
        #expect(untracked == [Fixture.addition("new", 1)])
    }

    @Test func deleteUntrackedNonASCIIFile() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("unicode")
        let file = try sandbox.write(Self.fileName, "bye\n", in: repository)
        try sandbox.write("keep.txt", "stay\n", in: repository)

        try await sandbox.makeIndexService().deleteUntrackedFilesDestructively(
            [GitRepositoryPath(Self.fileName)], in: repository
        )

        #expect(!FileManager.default.fileExists(atPath: file.path))
        #expect(try await sandbox.makeService().status(at: repository).status.changes == [
            .untracked("keep.txt"),
        ])
    }

    @Test func createListAndSwitchNonASCIIBranch() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("unicode")
        let service = sandbox.makeBranchService()

        try await service.createBranch(named: Self.branchName, switchToIt: false, in: repository)
        let listed = try await service.branches(in: repository).map(\.name)
        await #expect(throws: GitError.branchAlreadyExists(name: Self.branchName)) {
            try await service.createBranch(named: Self.branchName, switchToIt: false, in: repository)
        }
        try await service.switchBranch(to: Self.branchName, in: repository)

        // Scalar comparison: `String ==` would also accept a decomposed (NFD) ref name.
        #expect(listed.map { Array($0.unicodeScalars) }.contains(Array(Self.branchName.unicodeScalars)))
        #expect(listed.count == 2)
        let current = try await sandbox.git(["symbolic-ref", "--short", "HEAD"], in: repository).standardOutput
        #expect([UInt8](current) == Array((Self.branchName + "\n").utf8))
        let listedCurrent = try await service.branches(in: repository).first { $0.isCurrent }?.name
        #expect(listedCurrent.map { Array($0.unicodeScalars) } == Array(Self.branchName.unicodeScalars))
    }

    /// Renames an ASCII-named file to `name` with POSIX `rename(2)`, which keeps the exact UTF-8 bytes of `name`
    /// (Foundation file APIs may decompose them).
    private func placeFile(_ name: String, contents: String, in repository: URL, _ sandbox: GitTestSandbox) throws {
        let staging = try sandbox.write("staging.tmp", contents, in: repository)
        let status = rename(staging.path, repository.path + "/" + name)
        try #require(status == 0)
    }

    /// With `core.precomposeunicode=false` git uses argv bytes as given, and Foundation passes them decomposed
    /// (NFD); the `-c core.precomposeunicode=true` GitKit adds for non-ASCII arguments keeps refs and paths NFC.
    @Test func precomposeDisabledRepositoryStillGetsNFCNames() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("unicode")
        try await sandbox.git(["config", "core.precomposeunicode", "false"], in: repository)
        try placeFile(Self.fileName, contents: "x\n", in: repository, sandbox)
        try await sandbox.commitAll("nfc file", in: repository)
        try placeFile(Self.fileName, contents: "y\n", in: repository, sandbox)

        try await sandbox.makeBranchService().createBranch(named: Self.branchName, switchToIt: true, in: repository)
        let request = GitDiffRequest(path: GitRepositoryPath(Self.fileName), source: .unstaged)
        let diff = try await lines(sandbox.makeDiffService().diff(request, in: repository))

        let current = try await sandbox.git(["symbolic-ref", "--short", "HEAD"], in: repository).standardOutput
        #expect([UInt8](current) == Array((Self.branchName + "\n").utf8))
        #expect(diff == [Fixture.deletion("x", 1), Fixture.addition("y", 1)])
    }

    /// Known limitation, pinned: in a `core.precomposeunicode=false` repository a path stored decomposed (NFD)
    /// cannot be named on the command line (git receives the precomposed form), so its diff is empty.
    @Test func precomposeDisabledNFDPathIsNotReachable() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("unicode")
        try await sandbox.git(["config", "core.precomposeunicode", "false"], in: repository)
        let decomposed = Self.fileName.decomposedStringWithCanonicalMapping
        try placeFile(decomposed, contents: "x\n", in: repository, sandbox)
        try await sandbox.commitAll("nfd file", in: repository)
        try placeFile(decomposed, contents: "y\n", in: repository, sandbox)

        let request = GitDiffRequest(path: GitRepositoryPath(bytes: Array(decomposed.utf8)), source: .unstaged)
        #expect(try await sandbox.makeDiffService().diff(request, in: repository) == .noChanges)
    }
}
