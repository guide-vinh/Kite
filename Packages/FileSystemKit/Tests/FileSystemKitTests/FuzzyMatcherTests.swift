import CoreKit
@testable import FileSystemKit
import Testing

struct FuzzyMatcherTests {
    private func match(_ query: String, _ path: String) -> FuzzyMatch? {
        FuzzyMatcher(query: query).match(FuzzyCandidate(entry: IndexedEntry(relativePath: path, isDirectory: false)))
    }

    private func score(_ query: String, _ path: String) throws -> Int {
        try #require(match(query, path), "\(query) should match \(path)").score
    }

    @Test func contiguousBeatsScattered() throws {
        #expect(try score("abc", "xxabcxx") > score("abc", "xaxbxcx"))
    }

    @Test func wordStartBeatsMidWord() throws {
        #expect(try score("bar", "foo_bar") > score("bar", "foobar"))
        #expect(try score("bar", "foo-bar") > score("bar", "foobar"))
        #expect(try score("bar", "foo bar") > score("bar", "foobar"))
        #expect(try score("bar", "foo.bar") > score("bar", "foobar"))
    }

    @Test func camelCaseHumpBeatsMidWord() throws {
        #expect(try score("fb", "FooBar") > score("fb", "foobar"))
        #expect(match("fb", "FooBar")?.matchedOffsets == [0, 3])
    }

    @Test func basenameBeatsDirectory() throws {
        #expect(try score("foo", "x/foo.txt") > score("foo", "foo/x.txt"))
    }

    /// Step 37 item 5: the highlight goes to the file name whenever the name alone can hold the query.
    @Test func aQueryTheNameCanMatchIsHighlightedInTheName() {
        // The folder alignment scores higher (a contiguous path start), but the name holds "src" too.
        #expect(match("src", "src/Resource.swift")?.matchedOffsets == [6, 9, 10])
        // Already the best alignment.
        #expect(match("s", "Sources/Sample1.swift")?.matchedOffsets == [8])
    }

    @Test func aNameMatchAfterNonASCIIFoldersUsesPathOffsets() {
        #expect(match("ab", "tệp/ab/xab")?.matchedOffsets == [8, 9])
    }

    @Test func aQueryOnlyThePathCanMatchStaysInThePath() {
        #expect(match("so", "Sources/Main.swift")?.matchedOffsets == [0, 1])
        // Spans folder and name.
        #expect(match("smai", "Sources/Main.swift")?.matchedOffsets == [0, 8, 9, 10])
    }

    @Test func aHighlightMoveKeepsTheScoreOfTheBestAlignment() throws {
        let score = try score("src", "src/Resource.swift")
        #expect(score > 0)
        #expect(match("src", "src/Resource.swift")?.score == score)
    }

    @Test func pathStartAfterSlashCounts() throws {
        #expect(try score("ab", "x/ab") > score("ab", "xxab"))
    }

    @Test func choosesTheBestAlignmentNotTheFirst() {
        // Greedy matching would take the `a` and `b` of `ab_dir`; contiguous in the basename scores higher.
        #expect(match("ab", "axb/xab")?.matchedOffsets == [5, 6])
        #expect(match("ab", "ab/x")?.matchedOffsets == [0, 1])
    }

    @Test func caseInsensitiveAndWhitespaceIgnored() {
        #expect(match("README", "docs/readme.md")?.matchedOffsets == [5, 6, 7, 8, 9, 10])
        #expect(match("rd me", "readme")?.matchedOffsets == [0, 3, 4, 5])
    }

    @Test func offsetsAreUTF16() {
        // "😀" is two UTF-16 units; "ệ" one.
        #expect(match("abc", "😀/abc")?.matchedOffsets == [3, 4, 5])
        #expect(match("tệp", "Tệp Mới.txt")?.matchedOffsets == [0, 1, 2])
        // A decomposed name (as the file system returns it) matches a composed query; offsets cover whole characters.
        #expect(match("tệp", "Te\u{0323}\u{0302}p")?.matchedOffsets == [0, 1, 2, 3, 4])
    }

    /// AUDIT3 SE6: a query without Vietnamese accents finds the accented name, composed or decomposed, in any case;
    /// highlights cover whole characters of the name as written.
    @Test func missingAccentsStillMatch() {
        #expect(match("viet", "Việt Nam.txt")?.matchedOffsets == [0, 1, 2, 3])
        #expect(match("VIET NAM", "docs/Việt Nam.txt")?.matchedOffsets == [5, 6, 7, 8, 10, 11, 12])
        #expect(match("viet", "Vie\u{0323}\u{0302}t.txt")?.matchedOffsets == [0, 1, 2, 3, 4, 5])
        #expect(match("tep moi", "Tệp Mới.txt")?.matchedOffsets == [0, 1, 2, 4, 5, 6])
        #expect(match("việt", "viet.txt")?.matchedOffsets == [0, 1, 2, 3], "an accented query finds a plain name")
        #expect(match("vịt", "Việt") != nil, "accents are ignored on both sides")
    }

    @Test func nonMatchesAndEmptyQuery() {
        #expect(match("abc", "acb") == nil)
        #expect(match("abcd", "abc") == nil)
        #expect(match("", "abc") == nil)
        #expect(FuzzyMatcher(query: "  ").isEmpty)
    }

    /// The banded corpus scan (per keystroke) and the full table (offsets) must agree on every score.
    @Test(arguments: ["fobar", "f", "src", "ab", "xyz", "tệp", "a/b"])
    func corpusScanAgreesWithFullMatch(_ query: String) {
        let paths = [
            "src/FooBar.swift", "a/b/c/foo_bar.txt", "fxoxoxbxaxr", "Sources/App/Main.swift", "axb/xab", "x",
            "Te\u{0323}\u{0302}p/tệp.md", "aaaa/bbbb/abab",
        ]
        let candidates = paths.map { FuzzyCandidate(entry: IndexedEntry(relativePath: $0, isDirectory: false)) }
        let matcher = FuzzyMatcher(query: query)
        var scanned: [Int: Int] = [:]

        let corpus = FuzzyCorpus(candidates)
        let completed = corpus.scores(query: matcher.query, among: nil, cancellationStride: 1) { index, score in
            scanned[index] = Int(score)
        }

        #expect(completed)
        for (index, candidate) in candidates.enumerated() {
            #expect(scanned[index] == matcher.match(candidate)?.score, "\(paths[index])")
        }
    }

    @Test func maskBitsSeparateLettersDigitsAndOthers() {
        #expect(FuzzyCorpus.bit(UInt16(UInt8(ascii: "a"))) == 1)
        #expect(FuzzyCorpus.bit(UInt16(UInt8(ascii: "0"))) == 1 << 26)
        #expect(FuzzyCorpus.mask(Array("ab".utf16)) == 0b11)
        #expect(FuzzyCorpus.bit(UInt16(UInt8(ascii: "/"))) >= 1 << 36)
    }
}
