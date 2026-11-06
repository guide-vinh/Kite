import CoreKit
@testable import EditorKit
import Testing

struct DiffRowBuilderTests {
    private func hunk(_ lines: [(GitDiffLineKind, String)]) -> GitDiffHunk {
        var old = 1
        var new = 1
        let parsed = lines.map { kind, text -> GitDiffLine in
            defer {
                old += kind == .addition ? 0 : 1
                new += kind == .deletion ? 0 : 1
            }
            return GitDiffLine(
                kind: kind, text: text,
                oldLineNumber: kind == .addition ? nil : old, newLineNumber: kind == .deletion ? nil : new
            )
        }
        return GitDiffHunk(
            oldStart: 1,
            oldCount: old - 1,
            newStart: 1,
            newCount: new - 1,
            heading: "f()",
            lines: parsed
        )
    }

    @Test func unifiedKeepsPatchOrderUnderTheHeader() {
        let document = DiffRowBuilder.document(
            hunks: [hunk([(.context, "a"), (.deletion, "b"), (.addition, "c")])], language: .plainText
        )
        #expect(document.unified.rows.map(\.kind) == [.hunk, .context, .removed, .added])
        #expect(document.unified.rows[0].text == "@@ -1,2 +1,2 @@ f()")
        #expect(document.unified.hunkRows == [0])
        #expect(document.stats == DiffStats(added: 1, removed: 1))
    }

    @Test func splitPairsLinesAndFillsTheShorterSide() {
        let document = DiffRowBuilder.document(
            hunks: [hunk([(.deletion, "a"), (.addition, "A"), (.addition, "B"), (.context, "c"), (.deletion, "d")])],
            language: .plainText
        )
        #expect(document.splitOld.rows.map(\.kind) == [.hunk, .removed, .filler, .context, .removed])
        #expect(document.splitNew.rows.map(\.kind) == [.hunk, .added, .added, .context, .filler])
        #expect(document.splitOld.rows.count == document.splitNew.rows.count)
    }

    @Test func emphasisAppliesToPairsOnly() {
        let document = DiffRowBuilder.document(
            hunks: [hunk([(.deletion, "count += 1"), (.addition, "count += 2"), (.addition, "extra line")])],
            language: .plainText
        )
        let rows = document.unified.rows
        #expect(rows[1].emphasis == [9 ..< 10])
        #expect(rows[2].emphasis == [9 ..< 10])
        #expect(rows[3].emphasis.isEmpty)
    }

    @Test func eachSideIsLexedWithItsOwnState() {
        let document = DiffRowBuilder.document(
            hunks: [hunk([(.deletion, "/* open"), (.addition, "let a = 1"), (.context, "let b = 2 */")])],
            language: .swift
        )
        let rows = document.unified.rows
        #expect(rows[1].tokens.first?.role == .comment)
        #expect(rows[2].tokens.first?.role == .keyword)
        #expect(rows[3].tokens.first?.role == .keyword) // Context shows the new side.
    }

    @Test func aVeryLongLineIsNotAnalyzed() {
        let long = String(repeating: "let a = 1; ", count: DiffLimits.maxAnalyzedLineLength)
        let document = DiffRowBuilder.document(
            hunks: [hunk([(.deletion, long), (.addition, long + "x")])], language: .swift
        )
        #expect(document.unified.rows[1].tokens.isEmpty)
        #expect(document.unified.rows[1].emphasis.isEmpty)
    }

    @Test func columnOffsetsMapTextBackToRows() {
        let column = DiffColumn(rows: [
            DiffRow(kind: .context, text: "ab"),
            DiffRow(kind: .filler),
            .init(kind: .added, text: "é\tz"),
        ])
        #expect(column.text == "ab\n\né\tz")
        #expect(column.rowOffsets == [0, 3, 4])
        #expect(column.length == 7)
        #expect(column.row(containing: 0) == 0)
        #expect(column.row(containing: 3) == 1)
        #expect(column.row(containing: 5) == 2)
        #expect(column.widestRowColumns == 3 + DiffLimits.estimatedTabColumns - 1)
    }

    @Test func noHunksGiveEmptyColumns() {
        let document = DiffRowBuilder.document(hunks: [], language: .swift)
        #expect(document.unified.rows.isEmpty)
        #expect(document.unified.length == 0)
        #expect(document.unified.row(containing: 5) == 0)
    }
}
