import TerminalCore
import Testing

/// TE-IN-04: F1…F20 unmodified and with each of the 7 non-empty modifier sets (160 cases); F0 and F21 send nothing.
/// Columns follow `KeyModifierCase`: none, S, A(left), A(right), C, S+A, S+C, S+A+C.
struct KeyEncoderFunctionKeyTests {
    struct Row: Sendable, CustomTestStringConvertible {
        let number: Int
        let expected: [String]

        init(_ number: Int, _ expected: [String]) {
            self.number = number
            self.expected = expected
        }

        var testDescription: String {
            "F\(number)"
        }
    }

    static let rows: [Row] = [
        Row(1, [
            "\u{1B}OP", "\u{1B}[1;2P", "\u{1B}[1;3P", "\u{1B}[1;3P",
            "\u{1B}[1;5P", "\u{1B}[1;4P", "\u{1B}[1;6P", "\u{1B}[1;8P",
        ]),
        Row(2, [
            "\u{1B}OQ", "\u{1B}[1;2Q", "\u{1B}[1;3Q", "\u{1B}[1;3Q",
            "\u{1B}[1;5Q", "\u{1B}[1;4Q", "\u{1B}[1;6Q", "\u{1B}[1;8Q",
        ]),
        Row(3, [
            "\u{1B}OR", "\u{1B}[1;2R", "\u{1B}[1;3R", "\u{1B}[1;3R",
            "\u{1B}[1;5R", "\u{1B}[1;4R", "\u{1B}[1;6R", "\u{1B}[1;8R",
        ]),
        Row(4, [
            "\u{1B}OS", "\u{1B}[1;2S", "\u{1B}[1;3S", "\u{1B}[1;3S",
            "\u{1B}[1;5S", "\u{1B}[1;4S", "\u{1B}[1;6S", "\u{1B}[1;8S",
        ]),
        Row(5, [
            "\u{1B}[15~", "\u{1B}[15;2~", "\u{1B}[15;3~", "\u{1B}[15;3~",
            "\u{1B}[15;5~", "\u{1B}[15;4~", "\u{1B}[15;6~", "\u{1B}[15;8~",
        ]),
        Row(6, [
            "\u{1B}[17~", "\u{1B}[17;2~", "\u{1B}[17;3~", "\u{1B}[17;3~",
            "\u{1B}[17;5~", "\u{1B}[17;4~", "\u{1B}[17;6~", "\u{1B}[17;8~",
        ]),
        Row(7, [
            "\u{1B}[18~", "\u{1B}[18;2~", "\u{1B}[18;3~", "\u{1B}[18;3~",
            "\u{1B}[18;5~", "\u{1B}[18;4~", "\u{1B}[18;6~", "\u{1B}[18;8~",
        ]),
        Row(8, [
            "\u{1B}[19~", "\u{1B}[19;2~", "\u{1B}[19;3~", "\u{1B}[19;3~",
            "\u{1B}[19;5~", "\u{1B}[19;4~", "\u{1B}[19;6~", "\u{1B}[19;8~",
        ]),
        Row(9, [
            "\u{1B}[20~", "\u{1B}[20;2~", "\u{1B}[20;3~", "\u{1B}[20;3~",
            "\u{1B}[20;5~", "\u{1B}[20;4~", "\u{1B}[20;6~", "\u{1B}[20;8~",
        ]),
        Row(10, [
            "\u{1B}[21~", "\u{1B}[21;2~", "\u{1B}[21;3~", "\u{1B}[21;3~",
            "\u{1B}[21;5~", "\u{1B}[21;4~", "\u{1B}[21;6~", "\u{1B}[21;8~",
        ]),
        Row(11, [
            "\u{1B}[23~", "\u{1B}[23;2~", "\u{1B}[23;3~", "\u{1B}[23;3~",
            "\u{1B}[23;5~", "\u{1B}[23;4~", "\u{1B}[23;6~", "\u{1B}[23;8~",
        ]),
        Row(12, [
            "\u{1B}[24~", "\u{1B}[24;2~", "\u{1B}[24;3~", "\u{1B}[24;3~",
            "\u{1B}[24;5~", "\u{1B}[24;4~", "\u{1B}[24;6~", "\u{1B}[24;8~",
        ]),
        Row(13, [
            "\u{1B}[25~", "\u{1B}[25;2~", "\u{1B}[25;3~", "\u{1B}[25;3~",
            "\u{1B}[25;5~", "\u{1B}[25;4~", "\u{1B}[25;6~", "\u{1B}[25;8~",
        ]),
        Row(14, [
            "\u{1B}[26~", "\u{1B}[26;2~", "\u{1B}[26;3~", "\u{1B}[26;3~",
            "\u{1B}[26;5~", "\u{1B}[26;4~", "\u{1B}[26;6~", "\u{1B}[26;8~",
        ]),
        Row(15, [
            "\u{1B}[28~", "\u{1B}[28;2~", "\u{1B}[28;3~", "\u{1B}[28;3~",
            "\u{1B}[28;5~", "\u{1B}[28;4~", "\u{1B}[28;6~", "\u{1B}[28;8~",
        ]),
        Row(16, [
            "\u{1B}[29~", "\u{1B}[29;2~", "\u{1B}[29;3~", "\u{1B}[29;3~",
            "\u{1B}[29;5~", "\u{1B}[29;4~", "\u{1B}[29;6~", "\u{1B}[29;8~",
        ]),
        Row(17, [
            "\u{1B}[31~", "\u{1B}[31;2~", "\u{1B}[31;3~", "\u{1B}[31;3~",
            "\u{1B}[31;5~", "\u{1B}[31;4~", "\u{1B}[31;6~", "\u{1B}[31;8~",
        ]),
        Row(18, [
            "\u{1B}[32~", "\u{1B}[32;2~", "\u{1B}[32;3~", "\u{1B}[32;3~",
            "\u{1B}[32;5~", "\u{1B}[32;4~", "\u{1B}[32;6~", "\u{1B}[32;8~",
        ]),
        Row(19, [
            "\u{1B}[33~", "\u{1B}[33;2~", "\u{1B}[33;3~", "\u{1B}[33;3~",
            "\u{1B}[33;5~", "\u{1B}[33;4~", "\u{1B}[33;6~", "\u{1B}[33;8~",
        ]),
        Row(20, [
            "\u{1B}[34~", "\u{1B}[34;2~", "\u{1B}[34;3~", "\u{1B}[34;3~",
            "\u{1B}[34;5~", "\u{1B}[34;4~", "\u{1B}[34;6~", "\u{1B}[34;8~",
        ]),
    ]

    @Test func tableCoversF1ToF20WithEveryModifierSet() {
        #expect(Self.rows.map(\.number) == Array(1 ... 20))
        for row in Self.rows {
            #expect(row.expected.count == KeyModifierCase.allCases.count, "F\(row.number)")
        }
    }

    @Test(arguments: rows, KeyModifierCase.allCases)
    func functionKey(row: Row, modifiers: KeyModifierCase) {
        let event = KeyEvent(key: .function(row.number), modifiers: modifiers.modifiers)
        #expect(KeyEncoder.encode(event, options: .default) == Array(row.expected[modifiers.rawValue].utf8))
    }

    @Test(arguments: [0, 21, -1, 35], KeyModifierCase.allCases)
    func outOfRangeFunctionKeySendsNothing(number: Int, modifiers: KeyModifierCase) {
        let event = KeyEvent(key: .function(number), modifiers: modifiers.modifiers)
        #expect(KeyEncoder.encode(event, options: .default) == [])
    }

    /// DECCKM and DECKPAM do not change F1–F4.
    @Test func modesDoNotChangeFunctionKeys() {
        let options = KeyEncodingOptions(applicationCursorKeys: true, applicationKeypad: true)
        #expect(KeyEncoder.encode(KeyEvent(key: .function(1)), options: options) == Array("\u{1B}OP".utf8))
        #expect(KeyEncoder.encode(KeyEvent(key: .function(5)), options: options) == Array("\u{1B}[15~".utf8))
    }
}
