import CoreKit
import Foundation
@testable import GitKit
import os
import ProcessKit
import Testing

/// What Find in Files' `git grep` must never read (NFR-SEC-03) and how much output it may hold (review 24, R2 / R3).
struct GitGrepSearchBoundsTests {
    private static let secretPaths = [
        ".env", "sub/.env.local", "prod.env", "cfg/Staging.ENV", ".ssh/id_ed25519", "home/.ssh/config",
        "login.keychain", "sub/a.keychain-db",
    ]

    private func makeSearcher(_ sandbox: GitTestSandbox, maxOutputBytes: Int = GitKitLimits.grepMaxOutputBytes)
        -> GitGrepContentSearcher
    {
        GitGrepContentSearcher(
            runner: FoundationProcessRunner(logger: Logger(subsystem: GitTestSandbox.subsystem, category: "test")),
            locator: PathExecutableLocator(), environment: sandbox.environment,
            loggerFactory: LoggerFactory(subsystem: GitTestSandbox.subsystem), maxOutputBytes: maxOutputBytes
        )
    }

    private func paths(_ result: ContentSearchResult) -> Set<String> {
        Set(result.matches.map(\.relativePath))
    }

    /// Tracked and untracked secrets plus ordinary hidden files, all containing the query.
    private func makeRepository(_ sandbox: GitTestSandbox) async throws -> URL {
        let repository = try await sandbox.makeRepository("secrets")
        try sandbox.write(".gitignore", "*.local\n", in: repository)
        for path in Self.secretPaths {
            try sandbox.write(path, "TOKEN=needle\n", in: repository)
        }
        try sandbox.write(".hidden/x.txt", "needle hidden\n", in: repository)
        try sandbox.write("plain.txt", "needle\n", in: repository)
        try await sandbox.commitAll("tracked secrets", in: repository)
        try sandbox.write("untracked.env", "needle\n", in: repository)
        try sandbox.write(".hidden/new.txt", "needle\n", in: repository)
        return repository
    }

    /// The pathspecs keep git from opening the secrets: they are absent with every toggle combination, while hidden
    /// files follow the hidden toggle (excluded by pathspec too, not only filtered afterwards).
    @Test func secretsAreNeverSearchedAndHiddenFilesFollowTheToggle() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeRepository(sandbox)
        let searcher = makeSearcher(sandbox)

        let plain = try await searcher.search(ContentSearchQuery(pattern: "needle"), in: repository, limit: 100)
        let everything = try await searcher.search(
            ContentSearchQuery(pattern: "needle", includeIgnored: true, includeHidden: true), in: repository, limit: 100
        )

        #expect(paths(plain) == ["plain.txt"])
        #expect(paths(everything) == ["plain.txt", ".hidden/x.txt", ".hidden/new.txt"])
    }

    /// The pathspecs alone (without the after-the-fact filter) exclude what the rule says: real git, the exact
    /// arguments the searcher passes.
    @Test func gitItselfExcludesSecretsAndHiddenPaths() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeRepository(sandbox)

        func listed(includeHidden: Bool) async throws -> Set<String> {
            let query = ContentSearchQuery(pattern: "needle", includeIgnored: true, includeHidden: includeHidden)
            var arguments = GitGrepContentSearcher.arguments(for: query, maxCountPerFile: 100)
            arguments.insert("-l", at: 0)
            let output = try await sandbox.git(["grep"] + arguments, in: repository).standardOutput
            return Set(String(decoding: output, as: UTF8.self).split(separator: "\0").map(String.init))
        }

        #expect(try await listed(includeHidden: false) == ["plain.txt"])
        #expect(try await listed(includeHidden: true) == ["plain.txt", ".hidden/x.txt", ".hidden/new.txt"])
    }

    @Test func aRootInsideASSHFolderFindsNothingWithoutRunningGit() async throws {
        let runner = FakeProcessRunner(outcomes: [])
        let searcher = GitGrepContentSearcher(
            runner: runner, locator: FakeExecutableLocator(location: FakeGit.executable),
            environment: FakeGit.environment, loggerFactory: FakeGit.loggerFactory
        )
        let root = FakeGit.root.appendingPathComponent(".ssh", isDirectory: true)

        let result = try await searcher.search(
            ContentSearchQuery(pattern: "x", includeHidden: true),
            in: root,
            limit: 9
        )

        #expect(result == ContentSearchResult(matches: [], isTruncated: false))
        #expect(await runner.calls.isEmpty)
    }

    /// The searcher passes its byte limit, and a cut stream keeps its complete records, drops the incomplete last one
    /// and is reported as truncated even though the exit status is a signal and the result limit was not reached.
    @Test func truncatedOutputKeepsCompleteRecordsAndIsMarkedTruncated() async throws {
        let complete = Data("a.txt\u{0}1\u{0}1\u{0}foo\nb.txt\u{0}2\u{0}3\u{0}x foo\n".utf8)
        let cut = complete + Data("c.txt\u{0}4\u{0}".utf8)
        let stopped = ProcessResult(
            status: .signaled(SIGTERM), standardOutput: cut, standardError: Data(), isOutputTruncated: true
        )
        let runner = FakeProcessRunner(outcomes: [.success(stopped)])
        let searcher = GitGrepContentSearcher(
            runner: runner, locator: FakeExecutableLocator(location: FakeGit.executable),
            environment: FakeGit.environment, loggerFactory: FakeGit.loggerFactory, maxOutputBytes: 1234
        )

        let result = try await searcher.search(ContentSearchQuery(pattern: "foo"), in: FakeGit.root, limit: 100)

        #expect(result.matches.map(\.relativePath) == ["a.txt", "b.txt"])
        #expect(result.isTruncated)
        #expect(await runner.outputLimits == [1234])
    }

    /// Real git and the real runner: output over the byte limit is cut, git is stopped, the result is truncated.
    @Test func realGitOutputOverTheLimitIsTruncated() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("big")
        let lines = (1 ... 5000).map { "needle line \($0)" }.joined(separator: "\n")
        try sandbox.write("big.txt", lines + "\n", in: repository)
        try sandbox.write("small.txt", "needle\n", in: repository)
        let limit = 1024

        let cut = try await makeSearcher(sandbox, maxOutputBytes: limit).search(
            ContentSearchQuery(pattern: "needle"), in: repository, limit: 100_000
        )
        let whole = try await makeSearcher(sandbox).search(
            ContentSearchQuery(pattern: "needle"), in: repository, limit: 100_000
        )

        #expect(cut.isTruncated)
        #expect(!cut.matches.isEmpty)
        #expect(cut.matches.count < 100)
        #expect(cut.matches == Array(whole.matches.prefix(cut.matches.count)))
        #expect(!whole.isTruncated)
    }
}
