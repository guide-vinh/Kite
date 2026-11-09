import CoreKit
import FileSystemKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// The pure presentation helpers of Quick Open and Find in Files: highlights, snippets, rows, groups, glob fields.
struct SearchPresentationTests {
    private static let root = URL(filePath: "/project", directoryHint: .isDirectory)

    private func highlighted(_ text: AttributedString) -> [String] {
        text.runs.compactMap { run in
            run.backgroundColor == nil ? nil : String(text[run.range].characters)
        }
    }

    @Test func highlightsCoverTheUTF16RangesAsWholeCharacters() {
        var highlight = AttributeContainer()
        highlight.backgroundColor = .yellow
        let text = HighlightedText.attributed("👍🏽 foo bar foo", utf16Ranges: [5 ..< 8, 13 ..< 16], highlight: highlight)
        #expect(highlighted(text) == ["foo", "foo"])
        let partial = HighlightedText.attributed("a👍🏽b", utf16Ranges: [2 ..< 3, 9 ..< 12], highlight: highlight)
        #expect(highlighted(partial) == ["👍🏽"])
    }

    @Test func offsetsMergeIntoRanges() {
        #expect(HighlightedText.ranges(fromOffsets: [0, 1, 2, 5, 7, 8]) == [0 ..< 3, 5 ..< 6, 7 ..< 9])
        #expect(HighlightedText.ranges(fromOffsets: [3, 1, 2, 2]) == [1 ..< 4])
        #expect(HighlightedText.ranges(fromOffsets: []).isEmpty)
    }

    @Test func quickOpenRowSplitsHighlightsBetweenFolderAndName() {
        // "src/app/main.swift": s(0) a(4) m(8) a(9) i(10) n(11)
        let match = FuzzyMatch(
            entry: IndexedEntry(relativePath: "src/app/main.swift", isDirectory: false),
            score: 1,
            matchedOffsets: [0, 4, 7, 8, 9, 10, 11]
        )
        let row = QuickOpenRow(match: match, root: Self.root)
        #expect(row.name == "main.swift")
        #expect(row.folder == "src/app")
        #expect(row.folderHighlights == [0 ..< 1, 4 ..< 5]) // the "/" at 7 is dropped
        #expect(row.nameHighlights == [0 ..< 4])
        #expect(row.url == URL(filePath: "/project/src/app/main.swift"))
        #expect(!row.url.hasDirectoryPath)
    }

    /// Step 37 item 5, through the real matcher: a query the name can match is highlighted in the name, and a query
    /// only the folder can match stays in the folder.
    @Test func quickOpenRowHighlightsTheNameWheneverTheNameCanMatch() throws {
        func row(_ query: String, _ path: String) throws -> QuickOpenRow {
            let match = try #require(FuzzyMatcher(query: query).match(FuzzyCandidate(
                entry: IndexedEntry(relativePath: path, isDirectory: false)
            )))
            return QuickOpenRow(match: match, root: Self.root)
        }
        let name = try row("src", "src/Resource.swift")
        #expect(name.folderHighlights.isEmpty)
        #expect(name.nameHighlights == [2 ..< 3, 5 ..< 7])
        let pathOnly = try row("so", "Sources/Main.swift")
        #expect(pathOnly.nameHighlights.isEmpty)
        #expect(pathOnly.folderHighlights == [0 ..< 2])
    }

    @Test func quickOpenRowAtTheRootAndForAFolder() {
        let file = QuickOpenRow(
            match: FuzzyMatch(
                entry: IndexedEntry(relativePath: "tệp.md", isDirectory: false),
                score: 1,
                matchedOffsets: [0, 1]
            ),
            root: Self.root
        )
        #expect(file.folder.isEmpty)
        #expect(file.nameHighlights == [0 ..< 2])
        let folder = QuickOpenRow(
            match: FuzzyMatch(
                entry: IndexedEntry(relativePath: "Packages/Core", isDirectory: true),
                score: 1,
                matchedOffsets: [9]
            ),
            root: Self.root
        )
        #expect(folder.isDirectory)
        #expect(folder.url.hasDirectoryPath)
        #expect(folder.nameHighlights == [0 ..< 1])
    }

    @Test func openTabRowsShowTheRelativeFolderOrTheAbsoluteOne() {
        let inside = QuickOpenRow(file: URL(filePath: "/project/src/a.swift"), root: Self.root)
        #expect(inside.relativePath == "src/a.swift")
        #expect(inside.folder == "src")
        #expect(inside.nameHighlights.isEmpty)
        let outside = QuickOpenRow(file: URL(filePath: "/elsewhere/b.swift"), root: Self.root)
        #expect(outside.name == "b.swift")
        #expect(outside.folder.hasPrefix("/elsewhere"))
    }

    @Test func snippetKeepsShortLinesAndDropsIndentation() {
        let snippet = SearchSnippet(line: "\t    let foo = 1", ranges: [9 ..< 12])
        #expect(snippet.text == "let foo = 1")
        #expect(snippet.ranges == [4 ..< 7])
    }

    @Test func snippetCutsALongLineAroundTheFirstMatch() {
        let head = String(repeating: "x", count: 50)
        let line = head + "needle" + String(repeating: "y", count: 50)
        let snippet = SearchSnippet(line: line, ranges: [50 ..< 56], leadingCharacters: 4, maxCharacters: 20)
        #expect(snippet.text == "…xxxxneedleyyyyyyyyyy…")
        #expect(snippet.ranges == [5 ..< 11])
    }

    @Test func snippetDropsRangesOutsideTheShownText() {
        let line = String(repeating: "a", count: 30) + "foo" + String(repeating: "b", count: 30) + "foo"
        let snippet = SearchSnippet(line: line, ranges: [30 ..< 33, 63 ..< 66], leadingCharacters: 2, maxCharacters: 10)
        #expect(snippet.text == "…aafoobbbbb…")
        #expect(snippet.ranges == [3 ..< 6])
    }

    @Test func globFieldsSplitOnCommas() {
        #expect(GlobList.patterns(in: " *.swift, docs/* ,, a b ") == ["*.swift", "docs/*", "a b"])
        #expect(GlobList.patterns(in: "  ").isEmpty)
    }

    @Test func resultsAreGroupedByFileInOrderWithTheirCap() {
        func match(_ path: String, _ line: Int) -> ContentSearchMatch {
            ContentSearchMatch(relativePath: path, line: line, column: 1, lineText: "x", matchRanges: [0 ..< 1])
        }
        let result = ContentSearchResult(
            matches: [match("b/z.swift", 1), match("b/z.swift", 4), match("a.md", 2), match("b/z.swift", 9)],
            isTruncated: false,
            cappedFiles: ["a.md"]
        )
        let groups = FindResultGroup.groups(from: result, root: Self.root)
        #expect(groups.map(\.relativePath) == ["b/z.swift", "a.md"])
        #expect(groups.map { $0.matches.map(\.line) } == [[1, 4, 9], [2]])
        #expect(groups.map(\.isCapped) == [false, true])
        #expect(groups[0].name == "z.swift")
        #expect(groups[0].folder == "b")
        #expect(groups[1].folder.isEmpty)
        #expect(groups[0].url == URL(filePath: "/project/b/z.swift"))
    }
}
