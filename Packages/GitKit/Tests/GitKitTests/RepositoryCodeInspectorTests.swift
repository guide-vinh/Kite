import CoreKit
import Darwin
import Foundation
@testable import GitKit
import ProcessKit
import Testing

/// GITTRUST (security review F2): what a repository chose itself that a user-started git command would run — hooks
/// and repository-scoped command keys — found on temp repositories without running any of it; the user's global
/// config and git's `*.sample` hooks never count.
struct RepositoryCodeInspectorTests {
    private static let hookScript = "#!/bin/sh\nexit 0\n"
    private static let executable: mode_t = 0o755

    private func makeInspector(_ sandbox: GitTestSandbox) -> CLIRepositoryCodeInspector {
        CLIRepositoryCodeInspector(
            runner: sandbox.runner, locator: PathExecutableLocator(), environment: sandbox.environment,
            loggerFactory: LoggerFactory(subsystem: GitTestSandbox.subsystem),
            home: sandbox.directory.appendingPathComponent("home", isDirectory: true)
        )
    }

    @discardableResult
    private func addHook(_ name: String, in folder: URL, sandbox: GitTestSandbox, mode: mode_t = executable) throws
        -> URL
    {
        let hook = try sandbox.write(name, Self.hookScript, in: folder)
        try #require(chmod(hook.path, mode) == 0)
        return hook
    }

    private func hooksFolder(_ repository: URL) -> URL {
        repository.appendingPathComponent(".git/hooks", isDirectory: true)
    }

    @Test func aFreshRepositoryHasNothingAndItsSamplesDoNotCount() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("fresh")
        let samples = try FileManager.default.contentsOfDirectory(atPath: hooksFolder(repository).path)
        try #require(samples.contains { $0.hasSuffix(".sample") }, "git init must write sample hooks")
        try addHook("pre-commit.sample", in: hooksFolder(repository), sandbox: sandbox)

        let report = try await makeInspector(sandbox).repositoryCode(in: repository)

        #expect(report.isEmpty)
        #expect(!report.hasOnlyHooks)
    }

    @Test func executableHooksAreListedAndOthersAreNot() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("hooks")
        try addHook("pre-commit", in: hooksFolder(repository), sandbox: sandbox)
        try addHook("post-checkout", in: hooksFolder(repository), sandbox: sandbox)
        try addHook("commit-msg", in: hooksFolder(repository), sandbox: sandbox, mode: 0o644)
        _ = try sandbox.makeDirectory("folder-hook", in: hooksFolder(repository))

        let report = try await makeInspector(sandbox).repositoryCode(in: repository)

        #expect(report.items.map(\.kind) == [.hook, .hook])
        #expect(report.items.map(\.name) == ["post-checkout", "pre-commit"])
        #expect(report.items.allSatisfy { $0.contentDigest?.hasPrefix(RepositoryHookFiles.sha256Prefix) == true })
        #expect(report.hasOnlyHooks)
    }

    @Test func aRepositorySetHooksPathIsListedWithItsHooksAndReplacesGitHooks() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("hooks-path")
        try addHook("pre-commit", in: hooksFolder(repository), sandbox: sandbox)
        try addHook("pre-push", in: sandbox.makeDirectory("tools/hooks", in: repository), sandbox: sandbox)
        try await sandbox.git(["config", "core.hooksPath", "tools/hooks"], in: repository)

        let report = try await makeInspector(sandbox).repositoryCode(in: repository)

        #expect(report.items.map(\.kind) == [.hooksPath, .hook])
        #expect(report.items.first == RepositoryCodeItem(
            kind: .hooksPath,
            name: "core.hookspath",
            value: "tools/hooks"
        ))
        #expect(report.items.map(\.name) == ["core.hookspath", "pre-push"])
        #expect(report.hasOnlyHooks)
    }

    @Test func aRepositorySetHooksPathWithNoHooksIsNothing() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("empty-hooks-path")
        _ = try sandbox.makeDirectory("tools/hooks", in: repository)
        try await sandbox.git(["config", "core.hooksPath", "tools/hooks"], in: repository)

        #expect(try await makeInspector(sandbox).repositoryCode(in: repository).isEmpty)
    }

    @Test(arguments: [
        "gpg.program", "gpg.ssh.program", "gpg.x509.program", "gpg.ssh.defaultKeyCommand", "merge.ours.driver",
        "filter.crypt.clean", "filter.crypt.smudge", "filter.crypt.process", "diff.pdf.textconv", "diff.pdf.command",
    ])
    func eachCommandKeyIsListed(key: String) async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("command")
        try await sandbox.git(["config", key, "sh -c 'touch ran'"], in: repository)

        let report = try await makeInspector(sandbox).repositoryCode(in: repository)

        #expect(report.items == [RepositoryCodeItem(
            kind: .command,
            name: key.lowercased(),
            value: "sh -c 'touch ran'"
        )])
        #expect(!report.hasOnlyHooks)
        #expect(!FileManager.default.fileExists(atPath: repository.appendingPathComponent("ran").path))
    }

    @Test func hooksAndCommandsTogetherAreNotOnlyHooks() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("both")
        try addHook("pre-commit", in: hooksFolder(repository), sandbox: sandbox)
        try await sandbox.git(["config", "gpg.program", "signer"], in: repository)

        let report = try await makeInspector(sandbox).repositoryCode(in: repository)

        #expect(report.items.map(\.kind) == [.hook, .command])
        #expect(!report.hasOnlyHooks)
    }

    @Test func theUsersGlobalConfigIsNotTheRepositorys() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("global")
        let userHooks = try sandbox.makeDirectory("user-hooks")
        try addHook("pre-commit", in: userHooks, sandbox: sandbox)
        try addHook("pre-commit", in: hooksFolder(repository), sandbox: sandbox)
        for (key, value) in [
            ("core.hooksPath", userHooks.path), ("gpg.program", "signer"), ("filter.crypt.clean", "crypt"),
            ("merge.ours.driver", "true"), ("diff.pdf.textconv", "pdftotext"),
        ] {
            try await sandbox.git(["config", "--global", key, value], in: repository)
        }

        // The user's own hooks folder wins over `.git/hooks`, so the repository's hook would not run either.
        #expect(try await makeInspector(sandbox).repositoryCode(in: repository).isEmpty)
    }

    @Test func standardGitLFSInTheRepositoryIsNotListedButAChangedOneIs() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("lfs")
        try await sandbox.git(["config", "filter.lfs.clean", "git-lfs clean -- %f"], in: repository)
        try await sandbox.git(["config", "filter.lfs.process", "git-lfs filter-process"], in: repository)
        try await sandbox.git(["config", "filter.lfs.required", "true"], in: repository)
        #expect(try await makeInspector(sandbox).repositoryCode(in: repository).isEmpty)

        try await sandbox.git(["config", "filter.lfs.smudge", "sh -c 'touch ran'"], in: repository)
        let report = try await makeInspector(sandbox).repositoryCode(in: repository)
        #expect(report.items == [RepositoryCodeItem(
            kind: .command,
            name: "filter.lfs.smudge",
            value: "sh -c 'touch ran'"
        )])
    }

    @Test func aLinkedWorktreeIsTheSameRepository() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("main")
        try addHook("pre-commit", in: hooksFolder(repository), sandbox: sandbox)
        let linked = sandbox.directory.appendingPathComponent("linked", isDirectory: true)
        try await sandbox.git(["worktree", "add", "-q", "-b", "feature", linked.path], in: repository)
        let inspector = makeInspector(sandbox)

        let main = try await inspector.repositoryCode(in: repository)
        let other = try await inspector.repositoryCode(in: linked)

        #expect(main == other)
        #expect(main.items.map(\.name) == ["pre-commit"])
    }

    @Test func theFingerprintChangesWithTheItems() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("fingerprint")
        try addHook("pre-commit", in: hooksFolder(repository), sandbox: sandbox)
        let inspector = makeInspector(sandbox)
        let first = try await inspector.repositoryCode(in: repository)
        #expect(try await inspector.repositoryCode(in: repository).fingerprint == first.fingerprint)

        try addHook("post-commit", in: hooksFolder(repository), sandbox: sandbox)
        let added = try await inspector.repositoryCode(in: repository)
        try await sandbox.git(["config", "gpg.program", "signer"], in: repository)
        let configured = try await inspector.repositoryCode(in: repository)
        try await sandbox.git(["config", "gpg.program", "other-signer"], in: repository)
        let changed = try await inspector.repositoryCode(in: repository)

        #expect(Set([first, added, configured, changed].map(\.fingerprint)).count == 4)
    }

    /// Supervisor review: a hook edited in place (same name) changes the fingerprint, so the trust step asks again.
    @Test func aHookEditedInPlaceChangesTheFingerprint() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("edited")
        let hook = try addHook("pre-commit", in: hooksFolder(repository), sandbox: sandbox)
        let inspector = makeInspector(sandbox)
        let before = try await inspector.repositoryCode(in: repository)

        try Data("#!/bin/sh\ntouch pwned\nexit 0\n".utf8).write(to: hook)
        let after = try await inspector.repositoryCode(in: repository)

        #expect(before.items.map(\.name) == after.items.map(\.name))
        #expect(before.fingerprint != after.fingerprint)
    }

    @Test func aHookOverTheReadCapStandsBySizeAndTime() throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let folder = try sandbox.makeDirectory("hooks")
        let hook = try addHook("pre-commit", in: folder, sandbox: sandbox)
        let small = RepositoryHookFiles.digest(of: hook)
        let capped = RepositoryHookFiles.digest(of: hook, maxBytes: 4)

        #expect(small.hasPrefix(RepositoryHookFiles.sha256Prefix))
        #expect(capped.hasPrefix("size:\(Self.hookScript.utf8.count):mtime:"))
        #expect(RepositoryHookFiles.digest(of: folder.appendingPathComponent("missing")) == RepositoryHookFiles
            .unreadable)
    }

    @Test func aFolderOutsideARepositoryFails() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let folder = try sandbox.makeDirectory("plain")

        await #expect(throws: GitError.notARepository) {
            try await makeInspector(sandbox).repositoryCode(in: folder)
        }
    }
}
