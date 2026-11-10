@testable import EditorKit
import Foundation
import Testing

/// The fold region finder (step 44 item 5): indentation, brackets, Markdown headings and how they combine.
struct FoldRegionFinderTests {
    private static func regions(_ text: String, _ language: SyntaxLanguage, tabWidth: Int = 4) -> [FoldRegion] {
        let string = text as NSString
        return FoldRegionFinder.regions(
            in: string,
            lineIndex: LineIndex(text: string),
            language: language,
            tabWidth: tabWidth
        )
    }

    /// The hidden text of each region, with its header line.
    private static func hidden(_ text: String, _ language: SyntaxLanguage, tabWidth: Int = 4) -> [String] {
        let string = text as NSString
        return regions(text, language, tabWidth: tabWidth).map { region in
            "\(region.line):" + string.substring(with: NSRange(region.hidden))
        }
    }

    @Test func indentationRegionHidesTheDeeperLinesAfterItsHeader() {
        let text = "def run():\n    first()\n    second()\nafter()\n"
        #expect(Self.hidden(text, .python) == ["0:\n    first()\n    second()"])
    }

    @Test func blankLinesInsideBelongToTheRegionButNotTrailingOnes() {
        let text = "def run():\n    first()\n\n    second()\n\n\nafter()\n"
        #expect(Self.hidden(text, .python) == ["0:\n    first()\n\n    second()"])
    }

    @Test func nestedIndentationGivesNestedRegions() {
        let text = "a:\n  b:\n    c: 1\n  d: 2\ne: 3"
        #expect(Self.hidden(text, .yaml) == ["0:\n  b:\n    c: 1\n  d: 2", "1:\n    c: 1"])
    }

    @Test func tabsCountToTheNextTabStop() {
        let text = "root\n\tchild\n    same\nnext"
        #expect(Self.hidden(text, .plainText, tabWidth: 4) == ["0:\n\tchild\n    same"])
        #expect(Self.hidden("root\n\tchild\n  deeper\nnext", .plainText, tabWidth: 4) == ["0:\n\tchild\n  deeper"])
    }

    @Test func aLineWithoutDeeperLinesHasNoRegion() {
        #expect(Self.regions("one\ntwo\n\nthree\n", .plainText).isEmpty)
        #expect(Self.regions("", .plainText).isEmpty)
        #expect(Self.regions("    only indented\n", .plainText).isEmpty)
    }

    @Test func bracesFoldFromAfterTheOpenerToBeforeTheCloser() {
        let text = "func run() {\n    work()\n}\nlet x = 1\n"
        #expect(Self.hidden(text, .swift) == ["0:\n    work()\n"])
    }

    @Test func bracketsInStringsAndCommentsDoNotCount() {
        let text = """
        let a = "{" // {
        func run() {
            let b = "}"
            /* } */
        }
        """
        #expect(Self.hidden(text, .swift) == ["1:\n    let b = \"}\"\n    /* } */\n"])
    }

    @Test func blockCommentsSpanningLinesHideTheirBrackets() {
        let text = "/* {\n } */\nlet f = {\n  1\n}"
        // The comment's second line is indented deeper: an indentation region, as the comment has no bracket region.
        #expect(Self.hidden(text, .javaScript) == ["0:\n } */", "2:\n  1\n"])
    }

    @Test func nestedBracesAndElseBranchesEachFold() {
        let text = "if a {\n    if b {\n        c()\n    }\n} else {\n    d()\n}\n"
        #expect(Self.hidden(text, .swift) == [
            "0:\n    if b {\n        c()\n    }\n",
            "1:\n        c()\n    ",
            "4:\n    d()\n",
        ])
    }

    @Test func parenthesesAndSquareBracketsFoldWhenTheySpanLines() {
        let text = "call(a,\n     b)\nlet list = [\n  1,\n  2\n]\nsame(line)\n"
        #expect(Self.hidden(text, .typeScript) == ["0:a,\n     b", "2:\n  1,\n  2\n"])
    }

    @Test func theOutermostSpanningPairOfALineWins() {
        let text = "run({\n  x\n})\n"
        #expect(Self.hidden(text, .javaScript) == ["0:{\n  x\n}"])
    }

    @Test func unbalancedBracketsAreSkipped() {
        let text = "}\nfunc a() {\n  x\n)\n}\nfunc b() {\n  y\n"
        #expect(Self.hidden(text, .swift) == ["1:\n  x\n)\n", "5:\n  y"])
    }

    @Test func jsonObjectsAndArraysFold() {
        let text = "{\n  \"a\": [\n    1\n  ],\n  \"b\": \"{\"\n}"
        #expect(Self.hidden(text, .json) == ["0:\n  \"a\": [\n    1\n  ],\n  \"b\": \"{\"\n", "1:\n    1\n  "])
    }

    @Test func indentationFoldsLinesWithoutBracketRegionsInBraceLanguages() {
        let text = "let total = values\n    .map { $0 }\n    .reduce(0, +)\nfunc run() {\n    work()\n}\n"
        #expect(Self.hidden(text, .swift) == ["0:\n    .map { $0 }\n    .reduce(0, +)", "3:\n    work()\n"])
    }

    @Test func anIndentationRegionThatCrossesABracketRegionIsDropped() {
        let primary = [FoldRegion(line: 0, hidden: 5 ..< 20)]
        let secondary = [
            FoldRegion(line: 1, hidden: 10 ..< 25), // Starts inside, ends after: crosses.
            FoldRegion(line: 2, hidden: 2 ..< 8), // Starts before, ends inside: crosses.
            FoldRegion(line: 3, hidden: 11 ..< 15), // Inside: kept.
            FoldRegion(line: 4, hidden: 1 ..< 30), // Around: kept.
            FoldRegion(line: 0, hidden: 6 ..< 9), // Same header line: dropped.
        ]
        let merged = FoldRegionFinder.merge(primary: primary, secondary: secondary.sorted {
            $0.hidden.lowerBound < $1.hidden.lowerBound
        })
        #expect(merged.map(\.line) == [4, 0, 3])
    }

    @Test func markdownHeadingsFoldUpToTheNextHeadingOfTheSameLevel() {
        let text = "# Title\nintro\n## Part\nbody\n\n## Other\nmore\n\n# Next\nend"
        #expect(Self.hidden(text, .markdown) == [
            "0:\nintro\n## Part\nbody\n\n## Other\nmore",
            "2:\nbody",
            "5:\nmore",
            "8:\nend",
        ])
    }

    @Test func markdownHashesInFencedCodeAreNoHeadings() {
        let text = "# Title\n```sh\n# comment\n```\ntext\n#notaheading\n"
        #expect(Self.hidden(text, .markdown) == ["0:\n```sh\n# comment\n```\ntext\n#notaheading"])
    }

    @Test func aDocumentPastTheLimitHasNoRegions() {
        let lines = EditorLimits.foldScanMaxLines + 1
        let text = String(repeating: "a\n  b\n", count: lines / 2 + 1)
        #expect(LineIndex(text: text as NSString).lineCount > EditorLimits.foldScanMaxLines)
        #expect(Self.regions(text, .plainText).isEmpty)
        let small = "a\n  b\n"
        #expect(Self.regions(small, .plainText).count == 1)
    }

    @Test @MainActor func everyRegionHidesSomethingAndStartsOnItsHeaderLine() {
        let text = EditorPerformanceTests.swiftText(lines: 400)
        let string = text as NSString
        let index = LineIndex(text: string)
        let regions = Self.regions(text, .swift)
        #expect(!regions.isEmpty)
        for region in regions {
            #expect(!region.hidden.isEmpty)
            #expect(index.line(containing: region.hidden.lowerBound) == region.line)
        }
        #expect(Set(regions.map(\.line)).count == regions.count)
    }
}
