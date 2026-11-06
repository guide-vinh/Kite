import CoreKit
import Foundation
import GitKit
import Testing

/// Hunk headers and bodies: line numbers, counts, markers, CRLF.
struct GitDiffParserHunkTests {
    private typealias Fixture = DiffFixture

    @Test func twoHunksWithExactLineNumbersAndHeading() throws {
        let diff = try #require(try Fixture.fileDiff(Fixture.header + [
            "@@ -1,3 +1,3 @@ func top()",
            " one", "-two", "+TWO", " three",
            "@@ -10,2 +10,3 @@",
            " ten", "+ten and a half", " eleven",
        ]))
        #expect(diff.change == .modified)
        #expect(!diff.isBinary)
        #expect(diff.hunks == [
            GitDiffHunk(
                oldStart: 1, oldCount: 3, newStart: 1, newCount: 3, heading: "func top()",
                lines: [
                    Fixture.context("one", 1, 1), Fixture.deletion("two", 2), Fixture.addition("TWO", 2),
                    Fixture.context("three", 3, 3),
                ]
            ),
            GitDiffHunk(
                oldStart: 10, oldCount: 2, newStart: 10, newCount: 3, heading: "",
                lines: [
                    Fixture.context("ten", 10, 10), Fixture.addition("ten and a half", 11),
                    Fixture.context("eleven", 11, 12),
                ]
            ),
        ])
    }

    @Test func omittedCountMeansOne() throws {
        let diff = try #require(try Fixture.fileDiff(Fixture.header + ["@@ -1 +1 @@", "-a", "+b"]))
        let hunk = try #require(diff.hunks.first)
        let numbers: [Int] = [hunk.oldStart, hunk.oldCount, hunk.newStart, hunk.newCount]
        #expect(numbers == [1, 1, 1, 1])
        #expect(hunk.lines == [Fixture.deletion("a", 1), Fixture.addition("b", 1)])
    }

    @Test func linesThatLookLikeHeadersAreConsumedByCount() throws {
        let diff = try #require(try Fixture.fileDiff(Fixture.header + [
            "@@ -1,2 +1,2 @@", "--- x", "+++ y", " -- keep", "@@ -5 +5 @@", "-diff --git a b", "+@@ not a hunk",
        ]))
        #expect(diff.hunks.map(\.lines) == [
            [Fixture.deletion("-- x", 1), Fixture.addition("++ y", 1), Fixture.context("-- keep", 2, 2)],
            [Fixture.deletion("diff --git a b", 5), Fixture.addition("@@ not a hunk", 5)],
        ])
    }

    @Test func emptyLineInsideHunkIsContext() throws {
        let diff = try #require(try Fixture.fileDiff(Fixture.header + ["@@ -1,3 +1,3 @@", " a", "", "-b", "+c"]))
        #expect(diff.hunks.first?.lines == [
            Fixture.context("a", 1, 1), Fixture.context("", 2, 2), Fixture.deletion("b", 3), Fixture.addition("c", 3),
        ])
    }

    @Test func noNewlineAtEndOnOldSide() throws {
        let diff = try #require(try Fixture.fileDiff(Fixture.header + [
            "@@ -1 +1 @@", "-a", "\\ No newline at end of file", "+a",
        ]))
        let lines = try #require(diff.hunks.first?.lines)
        #expect(lines.map(\.isMissingFinalNewline) == [true, false])
        #expect(lines.map(\.kind) == [.deletion, .addition])
    }

    @Test func noNewlineAtEndOnNewSide() throws {
        let diff = try #require(try Fixture.fileDiff(Fixture.header + [
            "@@ -1 +1 @@", "-a", "+b", "\\ No newline at end of file",
        ]))
        #expect(diff.hunks.first?.lines.map(\.isMissingFinalNewline) == [false, true])
    }

    @Test func noNewlineAtEndOnBothSides() throws {
        let diff = try #require(try Fixture.fileDiff(Fixture.header + [
            "@@ -1,2 +1,2 @@", " x", "-a", "\\ No newline at end of file", "+b", "\\ No newline at end of file",
        ]))
        #expect(diff.hunks.first?.lines.map(\.isMissingFinalNewline) == [false, true, true])
    }

    @Test func carriageReturnIsRecordedAndStripped() throws {
        let diff = try #require(try Fixture.fileDiff(Fixture.header + ["@@ -1,2 +1,2 @@", " a\r", "-b\r", "+c"]))
        let lines = try #require(diff.hunks.first?.lines)
        #expect(lines.map(\.text) == ["a", "b", "c"])
        #expect(lines.map(\.hasCarriageReturn) == [true, true, false])
    }

    @Test func invalidUTF8LineTextIsLossy() throws {
        var bytes = [UInt8](Fixture.data(Fixture.header + ["@@ -1 +1 @@", "-a"]))
        bytes += [UInt8(ascii: "+"), 0xFF, UInt8(ascii: "\n")]
        guard case let .diff(diff) = try GitDiffParser().parse(Data(bytes)) else {
            Issue.record("expected a diff")
            return
        }
        #expect(diff.hunks.first?.lines.last?.text == "\u{FFFD}")
    }

    @Test func truncatedHunkFails() {
        expectParseFailed("fewer lines than counts") {
            _ = try Fixture.parse(Fixture.header + ["@@ -1,3 +1,3 @@", " a", "-b"])
        }
    }

    @Test func linesBeyondCountsFail() {
        expectParseFailed("extra line") { _ = try Fixture.parse(Fixture.header + ["@@ -1 +1 @@", "-a", "+b", "+c"]) }
        expectParseFailed("context over new count") {
            _ = try Fixture.parse(Fixture.header + ["@@ -1 +1,2 @@", "-a", " b"])
        }
    }

    @Test func malformedHunkHeadersFail() {
        for header in ["@@ -1 +1", "@@ -a +1 @@", "@@ -1,x +1 @@", "@@ -1 +1 @@x", "@@ 1 +1 @@"] {
            expectParseFailed(header) { _ = try Fixture.parse(Fixture.header + [header, "-a", "+b"]) }
        }
    }

    @Test func misplacedNoNewlineMarkerFails() {
        expectParseFailed("marker first") {
            _ = try Fixture.parse(Fixture.header + ["@@ -1 +1 @@", "\\ No newline at end of file", "-a", "+b"])
        }
        expectParseFailed("double marker") {
            _ = try Fixture.parse(Fixture.header + [
                "@@ -1 +1 @@", "-a", "\\ No newline at end of file", "\\ No newline at end of file", "+b",
            ])
        }
    }

    @Test func unknownHunkLineFails() {
        expectParseFailed { _ = try Fixture.parse(Fixture.header + ["@@ -1 +1 @@", "?a", "+b"]) }
    }

    @Test func moreLinesThanTheLimitIsTooLarge() throws {
        let lines = Fixture.header + ["@@ -1,2 +1,2 @@", "-a", "-b", "+c", "+d"]
        #expect(try Fixture.parse(lines, maxLines: 3) == .tooLarge)
        #expect(try Fixture.parse(lines, maxLines: 4) != .tooLarge)
    }
}
