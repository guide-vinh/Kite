import CoreKit
import FileSystemKit
import Foundation
import Testing

struct FileManagerContentSearcherTests {
    private static let loggerFactory = LoggerFactory(subsystem: "FileSystemKitTests")

    private func searcher(maxFileBytes: Int = FileSystemLimits
        .contentSearchMaxFileBytes) -> FileManagerContentSearcher
    {
        FileManagerContentSearcher(loggerFactory: Self.loggerFactory, maxFileBytes: maxFileBytes, maxMatchesPerFile: 3)
    }

    private func write(_ bytes: [UInt8], _ path: String, in temp: TemporaryDirectory) throws {
        try Data(bytes).write(to: temp.url.appending(path: path))
    }

    @Test func findsLinesWithColumnsRangesAndCRLF() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try temp.makeFile("a.txt", contents: "one\r\ntwo foo:Foo\r\n\r\nfoo")

        let result = try await searcher().search(ContentSearchQuery(pattern: "foo"), in: temp.url, limit: 10)

        #expect(result == ContentSearchResult(matches: [
            ContentSearchMatch(
                relativePath: "a.txt",
                line: 2,
                column: 5,
                lineText: "two foo:Foo",
                matchRanges: [4 ..< 7, 8 ..< 11]
            ),
            ContentSearchMatch(relativePath: "a.txt", line: 4, column: 1, lineText: "foo", matchRanges: [0 ..< 3]),
        ], isTruncated: false))
    }

    @Test func unicodeColumnsAreUTF16() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try temp.makeFile("tệp mới.txt", contents: "😀 xin chào\n")

        let result = try await searcher().search(ContentSearchQuery(pattern: "chào"), in: temp.url, limit: 10)

        #expect(result.matches.map(\.relativePath) == ["tệp mới.txt"])
        #expect(result.matches.first?.column == 8)
        #expect(result.matches.first?.matchRanges == [7 ..< 11])
    }

    @Test func binaryInvalidUTF8AndOversizedFilesAreSkipped() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try write(Array("foo".utf8) + [0] + Array("foo".utf8), "nul.bin", in: temp)
        try write(Array("foo ".utf8) + [0xFF, 0xFE], "latin.txt", in: temp)
        try temp.makeFile("big.txt", contents: "foo" + String(repeating: "x", count: 64))
        try temp.makeFile("small.txt", contents: "foo")

        let result = try await searcher(maxFileBytes: 32).search(
            ContentSearchQuery(pattern: "foo"),
            in: temp.url,
            limit: 10
        )

        #expect(result.matches.map(\.relativePath) == ["small.txt"])
    }

    @Test func utf8ByteOrderMarkIsDropped() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try write([0xEF, 0xBB, 0xBF] + Array("foo".utf8), "bom.txt", in: temp)

        let result = try await searcher().search(ContentSearchQuery(pattern: "foo"), in: temp.url, limit: 10)

        #expect(result.matches.first?.lineText == "foo")
        #expect(result.matches.first?.column == 1)
    }

    @Test func globsAndHiddenFilter() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try temp.makeDirectory("src")
        try temp.makeDirectory(".config")
        try temp.makeDirectory(".git")
        try temp.makeFile("src/a.swift", contents: "foo")
        try temp.makeFile("src/aTests.swift", contents: "foo")
        try temp.makeFile("src/b.md", contents: "foo")
        try temp.makeFile(".config/c.swift", contents: "foo")
        try temp.makeFile(".git/config", contents: "foo")
        let query = ContentSearchQuery(pattern: "foo", includeGlobs: ["*.swift"], excludeGlobs: ["*Tests.swift"])

        let hiddenOff = try await searcher().search(query, in: temp.url, limit: 10)
        var withHidden = query
        withHidden.includeHidden = true
        withHidden.includeGlobs = []
        let hiddenOn = try await searcher().search(withHidden, in: temp.url, limit: 10)

        #expect(hiddenOff.matches.map(\.relativePath) == ["src/a.swift"])
        #expect(Set(hiddenOn.matches.map(\.relativePath)) == ["src/a.swift", "src/b.md", ".config/c.swift"])
    }

    /// NFR-SEC-03: `.env*`, `.ssh/**` and keychains are never read, even with hidden files on; ordinary hidden files
    /// are
    /// read only with hidden files on.
    @Test func secretsAreNeverSearchedAndHiddenFilesOnlyWithTheToggle() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try temp.makeDirectory(".ssh")
        try temp.makeDirectory("sub")
        try temp.makeDirectory(".hidden")
        for path in [".env", "sub/.env.local", "prod.env", ".ssh/id_ed25519", "login.keychain", "sub/a.keychain-db"] {
            try temp.makeFile(path, contents: "token foo\n")
        }
        try temp.makeFile("plain.txt", contents: "foo\n")
        try temp.makeFile(".hidden/h.txt", contents: "foo\n")

        let hiddenOff = try await searcher().search(ContentSearchQuery(pattern: "foo"), in: temp.url, limit: 10)
        let hiddenOn = try await searcher().search(
            ContentSearchQuery(pattern: "foo", includeIgnored: true, includeHidden: true), in: temp.url, limit: 10
        )

        #expect(hiddenOff.matches.map(\.relativePath) == ["plain.txt"])
        #expect(Set(hiddenOn.matches.map(\.relativePath)) == ["plain.txt", ".hidden/h.txt"])
    }

    /// A project opened inside a `.ssh` folder (e.g. the folder itself) finds nothing.
    @Test func rootInsideASSHFolderFindsNothing() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        let folder = try temp.makeDirectory(".ssh")
        try temp.makeFile(".ssh/id_rsa", contents: "foo\n")

        let result = try await searcher().search(
            ContentSearchQuery(pattern: "foo", includeHidden: true), in: folder, limit: 10
        )

        #expect(result == ContentSearchResult(matches: [], isTruncated: false))
    }

    @Test func optionsAreApplied() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try temp.makeFile("a.txt", contents: "Foo\nfoobar\nfoo\nf.o\n")

        func lines(_ query: ContentSearchQuery) async throws -> [Int] {
            try await searcher().search(query, in: temp.url, limit: 10).matches.map(\.line)
        }

        #expect(try await lines(ContentSearchQuery(pattern: "foo", isCaseSensitive: true)) == [2, 3])
        #expect(try await lines(ContentSearchQuery(pattern: "foo", isWholeWord: true)) == [1, 3])
        #expect(try await lines(ContentSearchQuery(pattern: "f.o")) == [4])
        #expect(try await lines(ContentSearchQuery(pattern: "^f.o$", isRegex: true)) == [1, 3, 4])
    }

    @Test func perFileCapAndTotalLimitMarkTruncation() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try temp.makeFile("a.txt", contents: String(repeating: "foo\n", count: 5))
        try temp.makeFile("b.txt", contents: String(repeating: "foo\n", count: 5))

        let all = try await searcher().search(ContentSearchQuery(pattern: "foo"), in: temp.url, limit: 10)
        let capped = try await searcher().search(ContentSearchQuery(pattern: "foo"), in: temp.url, limit: 4)

        #expect(all.matches.count == 6) // 3 per file (`maxMatchesPerFile`)
        #expect(!all.isTruncated)
        #expect(all.cappedFiles == ["a.txt", "b.txt"])
        #expect(capped.matches.count == 4)
        #expect(capped.isTruncated)
        // Grouped by file: the first file's three lines come first.
        #expect(capped.matches.prefix(3).map(\.line) == [1, 2, 3])
        #expect(Set(capped.matches.prefix(3).map(\.relativePath)).count == 1)
    }

    @Test func emptyPatternFindsNothingAndInvalidRegexThrows() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try temp.makeFile("a.txt", contents: "foo")

        let empty = try await searcher().search(ContentSearchQuery(pattern: ""), in: temp.url, limit: 10)
        #expect(empty.matches.isEmpty)
        await #expect(throws: SearchError.invalidPattern) {
            try await searcher().search(ContentSearchQuery(pattern: "(", isRegex: true), in: temp.url, limit: 10)
        }
    }

    @Test func cancelledTaskThrowsCancelled() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try temp.makeFile("a.txt", contents: "foo")
        let searcher = searcher()
        let root = temp.url

        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await searcher.search(ContentSearchQuery(pattern: "foo"), in: root, limit: 10)
        }

        await #expect(throws: SearchError.cancelled) {
            try await task.value
        }
    }
}
