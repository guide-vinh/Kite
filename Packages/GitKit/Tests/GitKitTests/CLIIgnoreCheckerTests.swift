import CoreKit
import Foundation
import GitKit
import Testing

/// `CLIIgnoreChecker` against real git in temp repositories.
struct CLIIgnoreCheckerTests {
    private static let gitignore = "*.log\nbuild/\n!keep.log\n"

    /// A committed repository with `gitignore` and a force-added, tracked `tracked.log`.
    private func makeIgnoringRepository(_ sandbox: GitTestSandbox) async throws -> URL {
        let repository = try await sandbox.makeRepository("ignoring")
        try sandbox.write(".gitignore", Self.gitignore, in: repository)
        try sandbox.write("tracked.log", "t\n", in: repository)
        try await sandbox.git(["add", "-f", "tracked.log"], in: repository)
        try await sandbox.commitAll("ignore rules", in: repository)
        return repository
    }

    @Test func patternsDirectoriesNegationNestingAndTrackedFiles() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeIgnoringRepository(sandbox)
        let log = try sandbox.write("x.log", "", in: repository)
        let keep = try sandbox.write("keep.log", "", in: repository)
        let build = try sandbox.makeDirectory("build", in: repository)
        let buildOutput = try sandbox.write("build/out.o", "", in: repository)
        let nestedLog = try sandbox.write("a/b/c.log", "", in: repository)
        let nestedFolder = repository.appendingPathComponent("a/b", isDirectory: true)
        let plain = try sandbox.write("ok.txt", "", in: repository)
        let tracked = repository.appendingPathComponent("tracked.log")
        let inputs = [log, keep, build, buildOutput, nestedLog, nestedFolder, plain, tracked]

        let ignored = try await sandbox.makeIgnoreChecker().ignoredPaths(inputs, repositoryRoot: repository)

        #expect(ignored == [log, build, buildOutput, nestedLog])
    }

    @Test func nothingIgnoredIsEmpty() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("plain")
        let file = try sandbox.write("ok.txt", "", in: repository)

        let ignored = try await sandbox.makeIgnoreChecker().ignoredPaths([file], repositoryRoot: repository)

        #expect(ignored.isEmpty)
    }

    @Test func folderOutsideAnyRepositoryIsNotARepository() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let folder = try sandbox.makeDirectory("plain")
        let file = try sandbox.write("x.log", "", in: folder)

        await #expect(throws: GitError.notARepository) {
            try await sandbox.makeIgnoreChecker().ignoredPaths([file], repositoryRoot: folder)
        }
    }

    /// Spaces, Vietnamese, a NEWLINE and a leading `-` in names; both root spellings; outside paths dropped.
    @Test func unusualNamesSymlinkedFormsAndOutsidePaths() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeIgnoringRepository(sandbox)
        let realRepository = try GitTestSandbox.realPath(repository)
        let spaced = try sandbox.write("with space.log", "", in: repository)
        let vietnamese = try sandbox.write("tệp mới.log", "", in: repository)
        let newline = try sandbox.write("new\nline.log", "", in: repository)
        let newlineKept = try sandbox.write("keep\nme.txt", "", in: repository)
        try sandbox.write("-weird.log", "", in: repository)
        // The same file through the realpath form (`/private/var/...` on macOS).
        let weirdReal = realRepository.appendingPathComponent("-weird.log")
        let outside = try sandbox.write("outside.log", "", in: sandbox.directory)
        let inputs = [spaced, vietnamese, newline, newlineKept, weirdReal, outside, repository, realRepository]

        let checker = sandbox.makeIgnoreChecker()
        let viaPlainRoot = try await checker.ignoredPaths(inputs, repositoryRoot: repository)
        let viaRealRoot = try await checker.ignoredPaths(inputs, repositoryRoot: realRepository)

        let expected: Set<URL> = [spaced, vietnamese, newline, weirdReal]
        #expect(viaPlainRoot == expected)
        #expect(viaRealRoot == expected)
    }

    @Test func symlinkedFileKeepsItsOwnName() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeIgnoringRepository(sandbox)
        let target = try sandbox.write("target.txt", "", in: repository)
        let link = repository.appendingPathComponent("link.log")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)

        let ignored = try await sandbox.makeIgnoreChecker().ignoredPaths([link, target], repositoryRoot: repository)

        #expect(ignored == [link])
    }
}
