import TerminalCore
import Testing

/// TE-IN-04: Insert, Delete, PageUp, PageDown × 8 modifier sets; Delete under both `ForwardDeleteEncoding` values.
/// Columns follow `KeyModifierCase`: none, S, A(left), A(right), C, S+A, S+C, S+A+C.
struct KeyEncoderTildeTests {
    struct Row: Sendable, CustomTestStringConvertible {
        let key: KeyCode
        let forwardDelete: ForwardDeleteEncoding
        let expected: [String]

        init(_ key: KeyCode, _ forwardDelete: ForwardDeleteEncoding, _ expected: [String]) {
            self.key = key
            self.forwardDelete = forwardDelete
            self.expected = expected
        }

        var testDescription: String {
            "\(key) \(forwardDelete)"
        }
    }

    static let rows: [Row] = [
        Row(.insert, .vt220, [
            "\u{1B}[2~", "\u{1B}[2;2~", "\u{1B}[2;3~", "\u{1B}[2;3~",
            "\u{1B}[2;5~", "\u{1B}[2;4~", "\u{1B}[2;6~", "\u{1B}[2;8~",
        ]),
        Row(.forwardDelete, .vt220, [
            "\u{1B}[3~", "\u{1B}[3;2~", "\u{1B}[3;3~", "\u{1B}[3;3~",
            "\u{1B}[3;5~", "\u{1B}[3;4~", "\u{1B}[3;6~", "\u{1B}[3;8~",
        ]),
        // Unmodified Delete sends DEL; modified Delete keeps `CSI 3 ; m ~` (design choice).
        Row(.forwardDelete, .delete, [
            "\u{7F}", "\u{1B}[3;2~", "\u{1B}[3;3~", "\u{1B}[3;3~",
            "\u{1B}[3;5~", "\u{1B}[3;4~", "\u{1B}[3;6~", "\u{1B}[3;8~",
        ]),
        Row(.pageUp, .vt220, [
            "\u{1B}[5~", "\u{1B}[5;2~", "\u{1B}[5;3~", "\u{1B}[5;3~",
            "\u{1B}[5;5~", "\u{1B}[5;4~", "\u{1B}[5;6~", "\u{1B}[5;8~",
        ]),
        Row(.pageDown, .vt220, [
            "\u{1B}[6~", "\u{1B}[6;2~", "\u{1B}[6;3~", "\u{1B}[6;3~",
            "\u{1B}[6;5~", "\u{1B}[6;4~", "\u{1B}[6;6~", "\u{1B}[6;8~",
        ]),
    ]

    @Test func everyRowHasOneColumnPerModifierSet() {
        for row in Self.rows {
            #expect(row.expected.count == KeyModifierCase.allCases.count, "\(row.key)")
        }
    }

    @Test(arguments: rows, KeyModifierCase.allCases)
    func tildeKey(row: Row, modifiers: KeyModifierCase) {
        let options = KeyEncodingOptions(forwardDelete: row.forwardDelete)
        let event = KeyEvent(key: row.key, modifiers: modifiers.modifiers)
        #expect(KeyEncoder.encode(event, options: options) == Array(row.expected[modifiers.rawValue].utf8))
    }

    /// Insert/PageUp/PageDown do not change with the Delete setting.
    @Test(arguments: [KeyCode.insert, .pageUp, .pageDown])
    func forwardDeleteSettingOnlyAffectsDelete(key: KeyCode) {
        let vt220 = KeyEncoder.encode(KeyEvent(key: key), options: KeyEncodingOptions(forwardDelete: .vt220))
        let delete = KeyEncoder.encode(KeyEvent(key: key), options: KeyEncodingOptions(forwardDelete: .delete))
        #expect(vt220 == delete)
        #expect(delete.first == 0x1B)
    }

    /// DECCKM does not change the tilde keys.
    @Test func applicationCursorModeDoesNotChangeTildeKeys() {
        let options = KeyEncodingOptions(applicationCursorKeys: true)
        #expect(KeyEncoder.encode(KeyEvent(key: .pageUp), options: options) == Array("\u{1B}[5~".utf8))
    }
}
