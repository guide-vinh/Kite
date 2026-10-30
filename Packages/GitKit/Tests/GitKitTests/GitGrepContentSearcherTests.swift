import CoreKit
import Foundation
@testable import GitKit
import os
import ProcessKit
import Testing

/// `GitGrepContentSearcher` against real git in a temp repository.
struct GitGrepContentSearcherTests {
    private func makeSearcher(_ sandbox: GitTestSandbox, maxCount: Int = 100) -> GitGrepContentSearcher {
        GitGrepContentSearcher(
            runner: FoundationProcessRunner(logger: Logger(subsystem: GitTestSandbox.subsystem, category: "test")),
            locator: PathExecutableLocator(), environment: sandbox.environment,
            loggerFactory: LoggerFactory(subsystem: GitTestSandbox.subsystem), maxCountPerFile: maxCount
        )
    }

    private func makeRepository(_ sandbox: GitTestSandbox) async throws -> URL {
        let repository = try await sandbox.makeRepository("search")
        try sandbox.write(".gitignore", "*.log\n", in: repository)
        try sandbox.write("a.txt", "Foo\nfoobar\nfoo\nf.o\n", in: repository)
        try await sandbox.commitAll("files", in: repository)
        try sandbox.write("dir x/tệp\nmới.txt", "😀 two foo:Foo\r\n", in: repository)
        try sandbox.write("x.log", "foo ignored\n", in: repository)
        try sandbox.write(".hidden/h.txt", "foo hidden\n", in: repository)
        return repository
    }

    private func lines(_ sandbox: GitTestSandbox, _ query: ContentSearchQuery, in root: URL) async throws -> [String] {
        try await makeSearcher(sandbox).search(query, in: root, limit: 100).matches
            .map { "\($0.relativePath):\($0.line)" }
    }

    @Test func untrackedUnicodeNamesColumnsAndRanges() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeRepository(sandbox)

        let result = try await makeSearcher(sandbox).search(
            ContentSearchQuery(pattern: "foo", isCaseSensitive: true), in: repository, limit: 100
        )

        #expect(result == ContentSearchResult(matches: [
            ContentSearchMatch(relativePath: "a.txt", line: 2, column: 1, lineText: "foobar", matchRanges: [0 ..< 3]),
            ContentSearchMatch(relativePath: "a.txt", line: 3, column: 1, lineText: "foo", matchRanges: [0 ..< 3]),
            ContentSearchMatch(
                relativePath: "dir x/tệp\nmới.txt", line: 1, column: 8, lineText: "😀 two foo:Foo",
                matchRanges: [7 ..< 10]
            ),
        ], isTruncated: false))
    }

    @Test func caseWordRegexAndFixedStringOptions() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeRepository(sandbox)

        let insensitive = try await lines(sandbox, ContentSearchQuery(pattern: "FOO"), in: repository)
        let word = try await lines(sandbox, ContentSearchQuery(pattern: "foo", isWholeWord: true), in: repository)
        let regex = try await lines(sandbox, ContentSearchQuery(pattern: "^f.o$", isRegex: true), in: repository)
        let fixed = try await lines(sandbox, ContentSearchQuery(pattern: "f.o"), in: repository)

        #expect(insensitive == ["a.txt:1", "a.txt:2", "a.txt:3", "dir x/tệp\nmới.txt:1"])
        #expect(word == ["a.txt:1", "a.txt:3", "dir x/tệp\nmới.txt:1"])
        #expect(regex == ["a.txt:1", "a.txt:3", "a.txt:4"])
        #expect(fixed == ["a.txt:4"])
    }

    @Test func allOccurrencesOnALineAreHighlighted() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeRepository(sandbox)

        let result = try await makeSearcher(sandbox).search(
            ContentSearchQuery(pattern: "foo"),
            in: repository,
            limit: 100
        )

        #expect(result.matches.last?.matchRanges == [7 ..< 10, 11 ..< 14])
    }

    @Test func noMatchesIsEmptyNotAnError() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeRepository(sandbox)

        let result = try await makeSearcher(sandbox).search(
            ContentSearchQuery(pattern: "zzz"),
            in: repository,
            limit: 10
        )

        #expect(result == ContentSearchResult(matches: [], isTruncated: false))
    }

    @Test func invalidRegexIsInvalidPattern() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeRepository(sandbox)

        await #expect(throws: SearchError.invalidPattern) {
            try await makeSearcher(sandbox).search(
                ContentSearchQuery(pattern: "(", isRegex: true), in: repository, limit: 10
            )
        }
    }

    @Test func ignoredAndHiddenFilesFollowTheToggles() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeRepository(sandbox)
        let all = ContentSearchQuery(pattern: "foo", includeIgnored: true, includeHidden: true)

        let withIgnored = try await lines(sandbox, all, in: repository)

        #expect(withIgnored.contains("x.log:1"))
        #expect(withIgnored.contains(".hidden/h.txt:1"))
        #expect(!withIgnored.contains(".gitignore:1"))
        let plain = try await lines(sandbox, ContentSearchQuery(pattern: "foo"), in: repository)
        #expect(!plain.contains("x.log:1"))
        #expect(!plain.contains(".hidden/h.txt:1"))
    }

    @Test func globsFilterFiles() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeRepository(sandbox)

        let query = ContentSearchQuery(pattern: "foo", includeGlobs: ["*.txt"], excludeGlobs: ["dir x/*"])

        #expect(try await lines(sandbox, query, in: repository) == ["a.txt:1", "a.txt:2", "a.txt:3"])
    }

    @Test func limitAndPerFileMaxCount() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeRepository(sandbox)

        let capped = try await makeSearcher(sandbox).search(
            ContentSearchQuery(pattern: "foo"),
            in: repository,
            limit: 2
        )
        let perFile = try await makeSearcher(sandbox, maxCount: 1).search(
            ContentSearchQuery(pattern: "foo"), in: repository, limit: 100
        )

        #expect(capped.matches.count == 2)
        #expect(capped.isTruncated)
        #expect(perFile.matches.map(\.line) == [1, 1])
        #expect(!perFile.isTruncated)
    }

    /// Files whose lines reached `--max-count` are reported, so the UI can say "first N matches in this file".
    @Test func filesThatReachTheMaxCountAreReportedAsCapped() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeRepository(sandbox)

        // "foo" (case-insensitive): a.txt has 3 matching lines, the unicode file 1.
        let capped = try await makeSearcher(sandbox, maxCount: 2).search(
            ContentSearchQuery(pattern: "foo"), in: repository, limit: 100
        )
        let roomy = try await makeSearcher(sandbox, maxCount: 100).search(
            ContentSearchQuery(pattern: "foo"), in: repository, limit: 100
        )

        #expect(capped.matches.map(\.relativePath) == ["a.txt", "a.txt", "dir x/tệp\nmới.txt"])
        #expect(capped.cappedFiles == ["a.txt"])
        #expect(roomy.cappedFiles.isEmpty)
    }

    @Test func subfolderRootGivesPathsRelativeToIt() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeRepository(sandbox)
        let root = repository.appendingPathComponent("dir x", isDirectory: true)

        #expect(try await lines(sandbox, ContentSearchQuery(pattern: "two"), in: root) == ["tệp\nmới.txt:1"])
    }

    @Test func folderOutsideAnyRepositoryIsNotARepository() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let folder = try sandbox.makeDirectory("plain")

        await #expect(throws: SearchError.git(.notARepository)) {
            try await makeSearcher(sandbox).search(ContentSearchQuery(pattern: "foo"), in: folder, limit: 10)
        }
    }

    @Test func argumentsAreMachineReadableAndFollowTheOptions() {
        let base = [
            "--null", "-n", "--column", "-I", "--no-color", "--no-textconv", "--no-full-name", "--untracked",
            "--max-count", "7",
        ]
        let plain = GitGrepContentSearcher.arguments(for: ContentSearchQuery(pattern: "-x"), maxCountPerFile: 7)
        let all = GitGrepContentSearcher.arguments(
            for: ContentSearchQuery(
                pattern: "a|b", isCaseSensitive: true, isWholeWord: true, isRegex: true, includeIgnored: true
            ),
            maxCountPerFile: 7
        )

        let secrets = [
            ":(exclude,glob,icase)**/.env", ":(exclude,glob,icase)**/.env/**",
            ":(exclude,glob,icase)**/.env.*", ":(exclude,glob,icase)**/.env.*/**",
            ":(exclude,glob,icase)**/*.env", ":(exclude,glob,icase)**/*.env/**",
            ":(exclude,glob,icase)**/.ssh", ":(exclude,glob,icase)**/.ssh/**",
            ":(exclude,glob,icase)**/*.keychain", ":(exclude,glob,icase)**/*.keychain/**",
            ":(exclude,glob,icase)**/*.keychain-db", ":(exclude,glob,icase)**/*.keychain-db/**",
        ]
        let hidden = [":(exclude,glob,icase)**/.*", ":(exclude,glob,icase)**/.*/**"]
        let withHidden = GitGrepContentSearcher.arguments(
            for: ContentSearchQuery(pattern: "x", includeHidden: true), maxCountPerFile: 7
        )

        #expect(plain == base + ["-F", "-i", "-e", "-x", "--"] + secrets + hidden)
        #expect(all == base + ["--no-exclude-standard", "-E", "-w", "-e", "a|b", "--"] + secrets + hidden)
        #expect(withHidden == base + ["-F", "-i", "-e", "x", "--"] + secrets)
    }

    @Test func gitFailureOtherThanBadPatternIsAGitError() async throws {
        let runner = FakeProcessRunner(outcomes: [.success(FakeGit.result(.exited(2), stderr: "fatal: other"))])
        let searcher = GitGrepContentSearcher(
            runner: runner, locator: FakeExecutableLocator(location: FakeGit.executable),
            environment: FakeGit.environment, loggerFactory: FakeGit.loggerFactory
        )

        await #expect(throws: SearchError.git(.commandFailed(exitCode: 2))) {
            try await searcher.search(ContentSearchQuery(pattern: "x"), in: FakeGit.root, limit: 10)
        }
    }

    @Test func columnFallbackWhenICUFindsNothing() {
        // POSIX `[[:<:]]` is not ICU: the highlight comes from git's byte column.
        let record = GitGrepRecord(path: "a", line: 1, byteColumn: 7, text: "tệp foo_1 x")
        let match = GitGrepContentSearcher.match(record, locator: nil)
        #expect(match.matchRanges == [4 ..< 9])
        #expect(match.column == 5)
    }
}
