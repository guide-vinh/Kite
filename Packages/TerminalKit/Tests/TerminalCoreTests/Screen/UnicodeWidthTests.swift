@testable import TerminalCore
import Testing

/// `UnicodeWidth` against the rules of ADR 0031 D4 and the Unicode 15.0.0 data.
struct UnicodeWidthTests {
    struct Case: Sendable, CustomTestStringConvertible {
        let value: UInt32
        let width: Int
        let note: String

        var testDescription: String {
            "U+\(String(value, radix: 16, uppercase: true)) \(note)"
        }
    }

    static let cases: [Case] = [
        Case(value: 0x61, width: 1, note: "a"),
        Case(value: 0xE9, width: 1, note: "é precomposed"),
        Case(value: 0x301, width: 0, note: "combining acute (Mn)"),
        Case(value: 0x200D, width: 0, note: "ZWJ (Cf)"),
        Case(value: 0xFE0F, width: 0, note: "VS16 (Mn); widens a text-default emoji in the print path"),
        Case(value: 0x4E2D, width: 2, note: "中 (W)"),
        Case(value: 0xAC00, width: 2, note: "Hangul syllable (W)"),
        Case(value: 0xFF21, width: 2, note: "fullwidth A (F)"),
        Case(value: 0x1F600, width: 2, note: "grinning face (Emoji_Presentation)"),
        Case(value: 0x2764, width: 1, note: "heavy black heart, text default"),
        Case(value: 0xA1, width: 1, note: "inverted exclamation (A, ambiguous)"),
        Case(value: 0x3400, width: 2, note: "CJK Extension A"),
        Case(value: 0x2B740, width: 2, note: "plane 2"),
        Case(value: 0xE0001, width: 0, note: "language tag (Cf)"),
        Case(value: 0x10FFFF, width: 1, note: "last code point"),
        Case(value: 0x20, width: 1, note: "space (ASCII fast path)"),
        Case(value: 0x7E, width: 1, note: "tilde (ASCII fast path)"),
        Case(value: 0x3FFFD, width: 2, note: "last plane 3 default-W code point"),
        Case(value: 0x3FFFE, width: 1, note: "plane 3 noncharacter, not default W"),
        Case(value: 0x302A, width: 0, note: "ideographic tone mark (Mn and W: Mn wins)"),
    ]

    @Test(arguments: cases)
    func widthMatchesTheRules(testCase: Case) throws {
        let scalar = try #require(Unicode.Scalar(testCase.value))
        #expect(UnicodeWidth.width(of: scalar) == testCase.width)
    }

    /// The generated pair lists are sorted, non-overlapping, merged (no adjacent ranges) and disjoint.
    @Test func tablesAreSortedMergedAndDisjoint() {
        for table in [UnicodeWidthTable.zeroWidth, UnicodeWidthTable.doubleWidth, UnicodeWidthTable.narrowEmoji] {
            #expect(!table.isEmpty)
            #expect(table.count % 2 == 0)
            for index in stride(from: 0, to: table.count, by: 2) {
                #expect(table[index] <= table[index + 1])
                if index + 2 < table.count {
                    #expect(table[index + 1] + 1 < table[index + 2])
                }
            }
        }
        for index in stride(from: 0, to: UnicodeWidthTable.zeroWidth.count, by: 2) {
            #expect(!UnicodeWidth.contains(UnicodeWidthTable.zeroWidth[index], in: UnicodeWidthTable.doubleWidth))
        }
    }

    /// FR-TERM-50: the bases VS16 widens are the one-cell scalars with the Emoji property.
    @Test(arguments: [
        (UInt32(0x2611), true), (0x26A0, true), (0x23FA, true), (0x2733, true), (0x2764, true), (0x0031, true),
        (0x1F600, false), (0x61, false), (0x25CF, false), (0x4E2D, false),
    ])
    func narrowEmojiAreTheOneCellEmoji(value: UInt32, expected: Bool) throws {
        let scalar = try #require(Unicode.Scalar(value))
        #expect(UnicodeWidth.isNarrowEmoji(scalar) == expected)
        if expected {
            #expect(UnicodeWidth.width(of: scalar) == UnicodeWidth.narrow)
        }
    }
}
