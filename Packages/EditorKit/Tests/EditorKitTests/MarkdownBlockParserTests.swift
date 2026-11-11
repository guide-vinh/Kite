@testable import EditorKit
import Testing

/// `MarkdownBlockParser`: each block kind, nesting, edge cases, raw HTML as text and malformed input.
struct MarkdownBlockParserTests {
    private static func parse(_ text: String) -> [MarkdownBlock] {
        MarkdownBlockParser.parse(text)
    }

    @Test func atxAndSetextHeadingsWithAnchors() {
        let blocks = Self.parse("# Kite Notes\n## Install ##\n###### Six\n#NoSpace\nSetext One\n===\nSetext Two\n---")
        #expect(blocks == [
            .heading(level: 1, text: "Kite Notes", anchor: "kite-notes"),
            .heading(level: 2, text: "Install", anchor: "install"),
            .heading(level: 6, text: "Six", anchor: "six"),
            .heading(level: 1, text: "#NoSpace Setext One", anchor: "nospace-setext-one"),
            .heading(level: 2, text: "Setext Two", anchor: "setext-two"),
        ])
        #expect(Self.parse("####### Seven") == [.paragraph("####### Seven")])
    }

    @Test func repeatedHeadingsGetNumberedAnchors() {
        let blocks = Self.parse("# Usage\n# Usage\n# Usage!\n# Ünïcode Tiêu đề")
        #expect(blocks.map(Self.anchor) == ["usage", "usage-1", "usage-2", "ünïcode-tiêu-đề"])
    }

    @Test func paragraphsJoinSoftBreaksAndKeepHardBreaks() {
        let blocks = Self.parse("one\ntwo  \nthree\\\nfour\n\nnext paragraph")
        #expect(blocks == [.paragraph("one two\nthree\nfour"), .paragraph("next paragraph")])
    }

    @Test func inlineSyntaxStaysInTheText() {
        let text = "Some *emphasis*, **strong**, `code` and [a link](docs/guide.md)."
        #expect(Self.parse(text) == [.paragraph(text)])
    }

    @Test func fencedCodeKeepsItsTextAndLanguage() {
        let source = "```swift title\nlet a = 1\n\n  indented\n```\n~~~\n# not a heading\n~~~~\nafter"
        #expect(Self.parse(source) == [
            .code(language: "swift", text: "let a = 1\n\n  indented"),
            .code(language: nil, text: "# not a heading"),
            .paragraph("after"),
        ])
    }

    @Test func anUnclosedFenceRunsToTheEnd() {
        #expect(Self.parse("```\nopen\nforever") == [.code(language: nil, text: "open\nforever")])
    }

    @Test func indentedFenceLosesItsIndentation() {
        #expect(Self.parse("  ```\n  a\n    b\n  ```") == [.code(language: nil, text: "a\n  b")])
    }

    @Test func indentedCodeAndTabs() {
        let blocks = Self.parse("    first\n\n\tsecond\n    \nparagraph\n    lazy")
        #expect(blocks == [.code(language: nil, text: "first\n\nsecond"), .paragraph("paragraph lazy")])
    }

    @Test func blockQuotesNestAndContinueLazily() {
        let blocks = Self.parse("> quoted\nlazy line\n> > inner\n\n> second")
        #expect(blocks == [
            .quote([.paragraph("quoted lazy line"), .quote([.paragraph("inner")])]),
            .quote([.paragraph("second")]),
        ])
    }

    @Test func rulesInEveryForm() {
        #expect(Self.parse("***\n- - -\n___\n**") == [.rule, .rule, .rule, .paragraph("**")])
    }

    @Test func bulletListWithNestingAndContinuation() {
        let source = "- one\n  continued\n- two\n  - nested\n    - deeper\n* other list"
        #expect(Self.parse(source) == [
            .list(MarkdownList(isOrdered: false, start: 1, items: [
                MarkdownListItem(blocks: [.paragraph("one continued")]),
                MarkdownListItem(blocks: [
                    .paragraph("two"),
                    .list(MarkdownList(isOrdered: false, start: 1, items: [
                        MarkdownListItem(blocks: [
                            .paragraph("nested"),
                            .list(MarkdownList(
                                isOrdered: false, start: 1, items: [MarkdownListItem(blocks: [.paragraph("deeper")])]
                            )),
                        ]),
                    ])),
                ]),
            ])),
            .list(MarkdownList(
                isOrdered: false,
                start: 1,
                items: [MarkdownListItem(blocks: [.paragraph("other list")])]
            )),
        ])
    }

    @Test func orderedListsKeepTheirStart() {
        let blocks = Self.parse("3. three\n4. four\n\n1) paren")
        #expect(blocks == [
            .list(MarkdownList(isOrdered: true, start: 3, items: [
                MarkdownListItem(blocks: [.paragraph("three")]),
                MarkdownListItem(blocks: [.paragraph("four")]),
            ])),
            .list(MarkdownList(isOrdered: true, start: 1, items: [MarkdownListItem(blocks: [.paragraph("paren")])])),
        ])
    }

    @Test func taskItems() {
        let blocks = Self.parse("- [ ] open\n- [x] done\n- [X] also done\n- [y] not a task")
        guard case let .list(list) = blocks.first else {
            Issue.record("expected a list, got \(blocks)")
            return
        }
        #expect(list.items.map(\.isChecked) == [false, true, true, nil])
        #expect(list.items.map(\.blocks) == [
            [.paragraph("open")], [.paragraph("done")], [.paragraph("also done")], [.paragraph("[y] not a task")],
        ])
    }

    @Test func aListItemHoldsCodeAndQuotes() {
        let blocks = Self.parse("1. step\n\n   ```sh\n   make\n   ```\n   > note")
        #expect(blocks == [
            .list(MarkdownList(isOrdered: true, start: 1, items: [
                MarkdownListItem(blocks: [
                    .paragraph("step"), .code(language: "sh", text: "make"), .quote([.paragraph("note")]),
                ]),
            ])),
        ])
    }

    @Test func onlyAnOrderedListStartingAtOneInterruptsAParagraph() {
        #expect(Self.parse("text\n2. not a list") == [.paragraph("text 2. not a list")])
        #expect(Self.parse("text\n1. a list").count == 2)
    }

    @Test func pipeTablesWithAlignment() {
        let source = "| Name | Size | Kind |\n| :--- | ---: | :-: |\n| a.md | 1 KB |\nb | 2 | c | extra\n\nafter"
        #expect(Self.parse(source) == [
            .table(MarkdownTable(
                header: ["Name", "Size", "Kind"],
                alignments: [.leading, .trailing, .center],
                rows: [["a.md", "1 KB", ""], ["b", "2", "c"]]
            )),
            .paragraph("after"),
        ])
    }

    @Test func escapedPipesStayInTheCell() {
        let blocks = Self.parse("a | b\n--|--\n`x \\| y` | z")
        #expect(blocks == [
            .table(MarkdownTable(header: ["a", "b"], alignments: [.leading, .leading], rows: [["`x | y`", "z"]])),
        ])
    }

    @Test func aTableNeedsAMatchingDelimiterRow() {
        #expect(Self.parse("a | b\n--- | --- | ---") == [.paragraph("a | b --- | --- | ---")])
        #expect(Self.parse("a | b\nplain") == [.paragraph("a | b plain")])
    }

    @Test func imageOnlyParagraphsBecomeImages() {
        let blocks = Self
            .parse("![Logo](assets/logo.png)\n\n![a](x.png) ![b](<y z.png> \"Title\")\n\nSee ![c](c.png) here")
        #expect(blocks == [
            .images([MarkdownImage(alt: "Logo", source: "assets/logo.png")]),
            .images([
                MarkdownImage(alt: "a", source: "x.png"),
                MarkdownImage(alt: "b", source: "y z.png", title: "Title"),
            ]),
            .paragraph("See ![c](c.png) here"),
        ])
    }

    @Test func rawHTMLStaysText() {
        let source = "<div align=\"center\">\n<img src=\"https://example.invalid/a.png\">\n</div>\n\n<script>alert(1)</script>"
        #expect(Self.parse(source) == [
            .paragraph("<div align=\"center\"> <img src=\"https://example.invalid/a.png\"> </div>"),
            .paragraph("<script>alert(1)</script>"),
        ])
    }

    @Test func windowsLineEndingsAndEmptyInput() {
        #expect(Self.parse("# Title\r\nbody\r\n") == [
            .heading(level: 1, text: "Title", anchor: "title"),
            .paragraph("body"),
        ])
        #expect(Self.parse("").isEmpty)
        #expect(Self.parse("\n\n   \n").isEmpty)
    }

    @Test(arguments: ["[", "![", "![a](", "```", "> ", "- ", "1.", "|", "|-|", "* * ", "#", "\\", "[x]", "~~~~", "`"])
    func malformedInputNeverFails(source: String) {
        _ = Self.parse(source)
        _ = Self.parse(source + "\n" + source + "\ntext")
    }

    @Test func nestingBeyondTheLimitIsText() {
        let depth = MarkdownLimits.maxNesting + 4
        let source = String(repeating: ">", count: depth) + " deep"
        var block = Self.parse(source).first
        var quotes = 0
        while case let .quote(inner)? = block {
            quotes += 1
            block = inner.first
        }
        #expect(quotes == MarkdownLimits.maxNesting)
        #expect(block == .paragraph(String(repeating: ">", count: depth - MarkdownLimits.maxNesting) + " deep"))
    }

    private static func anchor(_ block: MarkdownBlock) -> String? {
        guard case let .heading(_, _, anchor) = block else {
            return nil
        }
        return anchor
    }
}
