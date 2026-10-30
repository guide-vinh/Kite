import CoreKit
import Testing

struct LineMatchLocatorTests {
    private func ranges(_ query: ContentSearchQuery, _ line: String) throws -> [Range<Int>] {
        try LineMatchLocator(query).ranges(in: line)
    }

    @Test func fixedStringFindsEveryOccurrenceCaseInsensitively() throws {
        #expect(try ranges(ContentSearchQuery(pattern: "foo"), "Foo foo xfoo") == [0 ..< 3, 4 ..< 7, 9 ..< 12])
    }

    @Test func caseSensitiveSkipsOtherCase() throws {
        let query = ContentSearchQuery(pattern: "foo", isCaseSensitive: true)
        #expect(try ranges(query, "Foo foo") == [4 ..< 7])
    }

    @Test func wholeWordRequiresNonWordNeighbours() throws {
        let query = ContentSearchQuery(pattern: "foo", isWholeWord: true)
        #expect(try ranges(query, "foo foobar _foo (foo) foo_") == [0 ..< 3, 17 ..< 20])
    }

    @Test func wholeWordTreatsLettersOutsideASCIIAsWordCharacters() throws {
        let query = ContentSearchQuery(pattern: "an", isWholeWord: true)
        #expect(try ranges(query, "ăn an") == [3 ..< 5])
    }

    @Test func fixedStringEscapesRegexMetacharacters() throws {
        let query = ContentSearchQuery(pattern: "a.b(")
        #expect(try ranges(query, "axb( a.b(") == [5 ..< 9])
    }

    @Test func regexMatches() throws {
        let query = ContentSearchQuery(pattern: "fo+[0-9]", isRegex: true)
        #expect(try ranges(query, "f1 foo2 fo3") == [3 ..< 7, 8 ..< 11])
    }

    @Test func emptyMatchesAreDropped() throws {
        let query = ContentSearchQuery(pattern: "x*", isRegex: true)
        #expect(try ranges(query, "ab xx") == [3 ..< 5])
    }

    /// A combining mark continues the letter before it, so a decomposed `é` after the match is not a word end.
    @Test func wholeWordTreatsCombiningMarksAsPartOfTheWord() throws {
        let query = ContentSearchQuery(pattern: "cafe", isWholeWord: true)
        #expect(try ranges(query, "cafe\u{301} cafe") == [6 ..< 10])
        #expect(try ranges(ContentSearchQuery(pattern: "\u{301}x", isWholeWord: true), "e\u{301}x").isEmpty)
    }

    @Test func rangesAreUTF16Offsets() throws {
        // "😀" is two UTF-16 units, "ệ" one (precomposed).
        #expect(try ranges(ContentSearchQuery(pattern: "tệp"), "😀 tệp") == [3 ..< 6])
    }

    @Test func invalidRegexOrEmptyPatternThrows() {
        #expect(throws: SearchError.invalidPattern) {
            try LineMatchLocator(ContentSearchQuery(pattern: "(", isRegex: true))
        }
        #expect(throws: SearchError.invalidPattern) {
            try LineMatchLocator(ContentSearchQuery(pattern: ""))
        }
    }

    @Test func matchesAnywhereChecksWholeText() throws {
        let locator = try LineMatchLocator(ContentSearchQuery(pattern: "^bar", isRegex: true))
        #expect(locator.matchesAnywhere(in: "foo\nbar\n"))
        #expect(!locator.matchesAnywhere(in: "foo bar\n"))
    }

    @Test func fallbackRangeConvertsByteColumnAndExtendsToWordEnd() {
        // "tệp" is 5 UTF-8 bytes; "x_1" starts at byte 7 (1-based), UTF-16 offset 4.
        #expect(LineMatchLocator.fallbackRange(in: "tệp x_1 y", byteColumn: 7) == 4 ..< 7)
        #expect(LineMatchLocator.fallbackRange(in: "a (b", byteColumn: 3) == 2 ..< 3)
        #expect(LineMatchLocator.fallbackRange(in: "abc", byteColumn: 4) == nil)
        #expect(LineMatchLocator.fallbackRange(in: "abc", byteColumn: 0) == nil)
    }
}
