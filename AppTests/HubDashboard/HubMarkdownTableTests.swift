@testable import Kite
import Testing

/// HUBV2: pipe tables in the hub's Markdown files, tolerant of hand edits.
struct HubMarkdownTableTests {
    @Test func readsHeaderAndRowsWithOptionalOuterPipes() {
        let tables = HubMarkdownTable.tables(in: """
        intro
        | A | Session  Name |
        |:--|--:|
        | one | two |
        three | four
        | five | six |

        | x |
        |---|
        | y |
        """)
        #expect(tables.count == 2)
        #expect(tables[0].header == ["A", "Session  Name"])
        #expect(tables[0].rows.map(\.cells) == [["one", "two"]])
        #expect(tables[0].column(["session name"]) == 1)
        #expect(tables[1].rows.map(\.cells) == [["y"]])
    }

    @Test func keepsEscapedPipesAndShortRows() {
        let table = HubMarkdownTable.tables(in: "| a | b |\n|---|---|\n| x \\| y | z |\n| only |\n")[0]
        #expect(table.rows[0].cells == ["x | y", "z"])
        #expect(table.rows[1].cell(1) == "")
        #expect(!table.cellCountMatches(table.rows[1]))
        #expect(table.rows[1].line == "| only |")
    }

    @Test func aPipeLineWithoutSeparatorIsNoTable() {
        #expect(HubMarkdownTable.tables(in: "| a | b |\n| c | d |").isEmpty)
        #expect(HubMarkdownTable.tables(in: "").isEmpty)
    }

    @Test func blankRowsAreBlank() {
        let table = HubMarkdownTable.tables(in: "| a | b |\n|---|---|\n| | |\n")[0]
        #expect(table.rows[0].isBlank)
    }
}
