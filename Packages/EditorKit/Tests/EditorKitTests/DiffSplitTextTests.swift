import CoreKit
@testable import EditorKit
import Foundation
import Testing

/// The text find searches in a split diff: reading order, and the way back to a column and row.
struct DiffSplitTextTests {
    private static func line(_ kind: GitDiffLineKind, _ text: String) -> GitDiffLine {
        GitDiffLine(kind: kind, text: text, oldLineNumber: 1, newLineNumber: 1)
    }

    /// Rows: hunk, context, removed/added pair, context, pair, context, removed-only, context, added-only, context.
    static let document = DiffRowBuilder.document(hunks: [GitDiffHunk(
        oldStart: 1, oldCount: 8, newStart: 1, newCount: 8, heading: "needle heading",
        lines: [
            line(.context, "ctx needle"),
            line(.deletion, "a needle"), line(.addition, "b plain"),
            line(.context, "mid"),
            line(.deletion, "plain"), line(.addition, "x needle needle"),
            line(.context, "mid2"),
            line(.deletion, "gone needle"),
            line(.context, "mid3"),
            line(.addition, "new needle"),
            line(.context, "end"),
        ]
    )], language: .plainText)

    private var text: DiffSplitText {
        Self.document.splitText
    }

    /// Every occurrence of `query` in the text, in the text's order.
    private func occurrences(of query: String, in string: String) -> [NSRange] {
        let source = string as NSString
        var found: [NSRange] = []
        var start = 0
        while start < source.length {
            let range = source.range(
                of: query, options: [], range: NSRange(location: start, length: source.length - start)
            )
            guard range.location != NSNotFound else {
                break
            }
            found.append(range)
            start = NSMaxRange(range)
        }
        return found
    }

    @Test func matchesRunInReadingOrderTopToBottomLeftBeforeRight() throws {
        let places = occurrences(of: "needle", in: text.string).compactMap(text.place(of:))
        #expect(places.map(\.side) == [.old, .new, .old, .new, .old, .new, .new, .old, .new])
        #expect(places.map(\.row) == [0, 0, 1, 1, 2, 4, 4, 6, 8])
    }

    @Test func aPlaceIsARangeOfTheColumnsOwnText() throws {
        for range in occurrences(of: "needle", in: text.string) {
            let place = try #require(text.place(of: range))
            let column = place.side == .old ? Self.document.splitOld : Self.document.splitNew
            #expect((column.text as NSString).substring(with: place.range) == "needle")
            #expect(column.row(containing: place.range.location) == place.row)
        }
    }

    @Test func aColumnRangeMapsBack() throws {
        for range in occurrences(of: "needle", in: text.string) {
            let place = try #require(text.place(of: range))
            #expect(text.range(of: place.range, on: place.side) == range)
        }
    }

    @Test func aFillerCellHasNoText() throws {
        // Row 6 is removed only: its right cell is the filler.
        let left = try #require(occurrences(of: "gone", in: text.string).first)
        let after = NSRange(location: NSMaxRange(text.cellRange(containing: left.location)) + 1, length: 0)
        let filler = text.cellRange(containing: after.location)
        #expect(filler.length == 0)
        #expect(text.place(of: after)?.side == .new)
        #expect(text.place(of: after)?.row == 6)
    }

    @Test func aRangeOutsideTheTextOrAcrossCellsHasNoPlace() throws {
        let length = (text.string as NSString).length
        #expect(text.place(of: NSRange(location: length + 1, length: 0)) == nil)
        #expect(text.place(of: NSRange(location: length - 1, length: 2)) == nil)
        #expect(text.place(of: NSRange(location: -1, length: 1)) == nil)
        let cell = text.cellRange(containing: 0)
        #expect(text.place(of: NSRange(location: 0, length: cell.length + 1)) == nil)
        #expect(text.place(of: NSRange(location: 0, length: cell.length))?.row == 0)
    }

    @Test func emptyTextIsSafe() {
        #expect(DiffSplitText.empty.string.isEmpty)
        #expect(DiffSplitText.empty.place(of: NSRange(location: 0, length: 0)) == nil)
        #expect(DiffSplitText.empty.range(of: NSRange(location: 3, length: 2), on: .new).length == 0)
        #expect(DiffSplitText.empty.range(fromRow: 0, throughRow: 4).length == 0)
    }

    @Test func aRowRangeSpansFromTheLeftCellToTheRightCell() throws {
        let row = text.range(fromRow: 2, throughRow: 2)
        #expect((text.string as NSString).substring(with: row) == "a needle\nb plain")
    }

    @Test func offsetsAreUTF16() throws {
        let unicode = DiffRowBuilder.document(hunks: [GitDiffHunk(
            oldStart: 1, oldCount: 1, newStart: 1, newCount: 1, heading: "",
            lines: [Self.line(.deletion, "🎉 ệ needle"), Self.line(.addition, "e\u{0323}\u{0302} needle")]
        )], language: .plainText)
        let split = unicode.splitText
        let places = try occurrences(of: "needle", in: split.string).map { try #require(split.place(of: $0)) }
        #expect((unicode.splitOld.text as NSString).substring(with: places[0].range) == "needle")
        #expect((unicode.splitNew.text as NSString).substring(with: places[1].range) == "needle")
    }
}
