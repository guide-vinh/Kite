import CoreKit
import Foundation
import GitKit
import Testing

/// `CLIIgnoreChecker` where git refuses a path (exit 128) or another repository's rules apply: submodules, nested
/// repositories and symlinked folders, against real git in temp repositories.
struct CLIIgnoreCheckerNestedTests {
    /// `outer` ignores `*.log`; its submodule `module` ignores `*.tmp`, and that one's submodule `inner` ignores `*.o`.
    private struct Fixture {
        let sandbox: GitTestSandbox
        let outer: URL
        let module: URL
        let inner: URL

        func ignored(
            _ paths: [URL],
            maxPaths: Int = GitKitLimits.checkIgnoreMaxPathsPerBatch
        ) async throws -> Set<URL> {
            try await sandbox.makeIgnoreChecker(maxPaths: maxPaths).ignoredPaths(paths, repositoryRoot: outer)
        }
    }

    private static let addSubmodule = ["-c", "protocol.file.allow=always", "submodule", "--quiet", "add"]

    private func makeRepository(
        _ name: String,
        ignoring pattern: String,
        _ sandbox: GitTestSandbox
    ) async throws -> URL {
        let repository = try await sandbox.makeRepository(name)
        try sandbox.write(".gitignore", pattern + "\n", in: repository)
        try await sandbox.commitAll("ignore rules", in: repository)
        return repository
    }

    private func addSubmodule(
        _ source: URL,
        at path: String,
        in repository: URL,
        _ sandbox: GitTestSandbox
    ) async throws {
        try await sandbox.git(Self.addSubmodule + [source.path, path], in: repository)
        try await sandbox.commitAll("submodule", in: repository)
    }

    private func makeFixture(_ sandbox: GitTestSandbox, modulePath: String = "module") async throws -> Fixture {
        let innerSource = try await makeRepository("inner-source", ignoring: "*.o", sandbox)
        let moduleSource = try await makeRepository("module-source", ignoring: "*.tmp", sandbox)
        try await addSubmodule(innerSource, at: "inner", in: moduleSource, sandbox)
        let outer = try await makeRepository("outer", ignoring: "*.log", sandbox)
        try await addSubmodule(moduleSource, at: modulePath, in: outer, sandbox)
        let module = outer.appendingPathComponent(modulePath, isDirectory: true)
        try await sandbox.git(
            ["-c", "protocol.file.allow=always", "submodule", "--quiet", "update", "--init", "--recursive"], in: outer
        )
        return Fixture(
            sandbox: sandbox, outer: outer, module: module,
            inner: module.appendingPathComponent("inner", isDirectory: true)
        )
    }

    @Test func submoduleIsJudgedByItsOwnRules() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let fixture = try await makeFixture(sandbox)
        let temporary = try sandbox.write("a.tmp", "", in: fixture.module)
        let deep = try sandbox.write("src/b.tmp", "", in: fixture.module)
        let log = try sandbox.write("a.log", "", in: fixture.module)
        let gitFile = fixture.module.appendingPathComponent(".git")

        let ignored = try await fixture.ignored([temporary, deep, log, gitFile, fixture.inner])

        #expect(ignored == [temporary, deep])
    }

    @Test func nestedSubmoduleIsJudgedByItsOwnRules() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let fixture = try await makeFixture(sandbox)
        let object = try sandbox.write("a.o", "", in: fixture.inner)
        let temporary = try sandbox.write("a.tmp", "", in: fixture.inner)

        #expect(try await fixture.ignored([object, temporary]) == [object])
    }

    /// One call with paths of every repository, in batches of one, two and all; the submodule's folder itself is the
    /// outer repository's path.
    @Test(arguments: [1, 2, 1000])
    func mixedBatchKeepsEveryRepositoryApart(maxPaths: Int) async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let fixture = try await makeFixture(sandbox)
        var ignored: Set<URL> = []
        var kept: [URL] = [fixture.module, fixture.inner]
        for (folder, pattern) in [(fixture.outer, "log"), (fixture.module, "tmp"), (fixture.inner, "o")] {
            for kind in ["log", "tmp", "o"] {
                let file = try sandbox.write("same.\(kind)", "", in: folder)
                if kind == pattern {
                    ignored.insert(file)
                } else {
                    kept.append(file)
                }
            }
        }

        #expect(try await fixture.ignored(kept + ignored, maxPaths: maxPaths) == ignored)
    }

    @Test func spacesAndUnicodeInASubmodule() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let fixture = try await makeFixture(sandbox, modulePath: "thư viện/mô đun")
        let temporary = try sandbox.write("tệp mới/bản nháp.tmp", "", in: fixture.module)
        let kept = try sandbox.write("tệp mới/new\nline.txt", "", in: fixture.module)

        #expect(try await fixture.ignored([temporary, kept]) == [temporary])
    }

    /// No `.git` in the submodule's folder: git refuses its paths, no repository has rules for them.
    @Test(arguments: ["module", "thư viện/mô đun"])
    func uninitialisedSubmoduleIsNotIgnored(modulePath: String) async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let fixture = try await makeFixture(sandbox, modulePath: modulePath)
        try await sandbox.git(["submodule", "--quiet", "deinit", "--force", modulePath], in: fixture.outer)
        let file = try sandbox.write("a.log", "", in: fixture.module)
        let deep = try sandbox.write("src/b.log", "", in: fixture.module)
        let sibling = try sandbox.write("sub/c.log", "", in: fixture.outer)

        #expect(try await fixture.ignored([file, deep]).isEmpty)
        #expect(try await fixture.ignored([file, sibling, deep]) == [sibling])
    }

    /// A `.git` file that leads nowhere (a copied submodule) is no repository.
    @Test func submoduleWithABrokenGitFileIsNotIgnored() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let fixture = try await makeFixture(sandbox)
        try sandbox.write(".git", "gitdir: ../gone\n", in: fixture.module)
        let file = try sandbox.write("a.log", "", in: fixture.module)

        #expect(try await fixture.ignored([file]).isEmpty)
    }

    /// Not submodules: an untracked repository and a folder whose `.git` leads nowhere (the outer rules stay).
    @Test func nestedRepositoryAndAFolderWithABrokenGitFile() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let outer = try await makeRepository("outer", ignoring: "*.log", sandbox)
        let nested = try await makeRepository("outer/nested", ignoring: "*.tmp", sandbox)
        let nestedLog = try sandbox.write("a.log", "", in: nested)
        let nestedTemporary = try sandbox.write("a.tmp", "", in: nested)
        try sandbox.write("stale/.git", "gitdir: ../gone\n", in: outer)
        let staleLog = try sandbox.write("stale/a.log", "", in: outer)

        let ignored = try await sandbox.makeIgnoreChecker().ignoredPaths(
            [nestedLog, nestedTemporary, staleLog], repositoryRoot: outer
        )

        #expect(ignored == [nestedTemporary, staleLog])
    }

    /// Links to a folder outside, to one inside, into a submodule, and to nothing.
    @Test func pathsBehindASymlinkedFolderAreNotIgnored() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let fixture = try await makeFixture(sandbox)
        let targets = try [
            "out": sandbox.makeDirectory("elsewhere"),
            "in": sandbox.makeDirectory("src", in: fixture.outer),
            "sub": fixture.module,
            "gone": fixture.outer.appendingPathComponent("nowhere", isDirectory: true),
        ]
        var behind: [URL] = []
        for (name, target) in targets {
            let link = fixture.outer.appendingPathComponent("link-\(name)")
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
            behind.append(link.appendingPathComponent("a.log"))
            behind.append(link.appendingPathComponent("a.tmp"))
        }
        let own = try sandbox.write("own.log", "", in: fixture.outer)

        #expect(try await fixture.ignored(behind).isEmpty)
        #expect(try await fixture.ignored(behind + [own]) == [own])
    }

    /// Any other failure of git in a nested folder is reported.
    @Test func otherFailuresAreStillReported() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let fixture = try await makeFixture(sandbox)
        let file = try sandbox.write("src/a.log", "", in: fixture.outer)
        try sandbox.write(".git/index", "not an index", in: fixture.outer)

        await #expect(throws: GitError.commandFailed(exitCode: 128)) {
            try await fixture.ignored([file])
        }
    }
}
