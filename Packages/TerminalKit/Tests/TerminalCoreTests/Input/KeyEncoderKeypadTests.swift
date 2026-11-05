import TerminalCore
import Testing

/// TE-IN-04: every keypad key in numeric (DECKPNM) and application (DECKPAM) mode, LNM, and modified keypad keys.
struct KeyEncoderKeypadTests {
    struct Row: Sendable, CustomTestStringConvertible {
        let key: KeypadKey
        let numeric: [UInt8]
        let application: String

        init(_ key: KeypadKey, _ numeric: [UInt8], _ application: String) {
            self.key = key
            self.numeric = numeric
            self.application = application
        }

        var testDescription: String {
            "\(key)"
        }
    }

    static let rows: [Row] = [
        Row(.digit0, [0x30], "\u{1B}Op"),
        Row(.digit1, [0x31], "\u{1B}Oq"),
        Row(.digit2, [0x32], "\u{1B}Or"),
        Row(.digit3, [0x33], "\u{1B}Os"),
        Row(.digit4, [0x34], "\u{1B}Ot"),
        Row(.digit5, [0x35], "\u{1B}Ou"),
        Row(.digit6, [0x36], "\u{1B}Ov"),
        Row(.digit7, [0x37], "\u{1B}Ow"),
        Row(.digit8, [0x38], "\u{1B}Ox"),
        Row(.digit9, [0x39], "\u{1B}Oy"),
        Row(.decimal, [0x2E], "\u{1B}On"),
        Row(.enter, [0x0D], "\u{1B}OM"),
        Row(.plus, [0x2B], "\u{1B}Ok"),
        Row(.minus, [0x2D], "\u{1B}Om"),
        Row(.multiply, [0x2A], "\u{1B}Oj"),
        Row(.divide, [0x2F], "\u{1B}Oo"),
        Row(.equals, [0x3D], "\u{1B}OX"),
    ]

    private static func encode(_ key: KeypadKey, _ modifiers: KeyModifiers, _ options: KeyEncodingOptions) -> [UInt8] {
        KeyEncoder.encode(KeyEvent(key: .keypad(key), modifiers: modifiers), options: options)
    }

    private static func encode(_ key: KeypadKey, _ options: KeyEncodingOptions) -> [UInt8] {
        encode(key, [], options)
    }

    @Test func tableCoversEveryKeypadKey() {
        #expect(Set(Self.rows.map(\.key)) == Set(KeypadKey.allCases))
        #expect(Self.rows.count == KeypadKey.allCases.count)
    }

    @Test(arguments: rows)
    func numericMode(row: Row) {
        #expect(Self.encode(row.key, KeyEncodingOptions(applicationKeypad: false)) == row.numeric)
    }

    @Test(arguments: rows)
    func applicationMode(row: Row) {
        #expect(Self.encode(row.key, KeyEncodingOptions(applicationKeypad: true)) == Array(row.application.utf8))
    }

    @Test func keypadEnterWithNewLineMode() {
        #expect(Self.encode(.enter, KeyEncodingOptions(newLineMode: true)) == [0x0D, 0x0A])
        let application = KeyEncodingOptions(applicationKeypad: true, newLineMode: true)
        #expect(Self.encode(.enter, application) == Array("\u{1B}OM".utf8))
    }

    /// Rule 9 design choice: a modified keypad key is its numeric-mode character, also under DECKPAM, and the
    /// Control/Meta rules apply to that character; either Option is Meta (keypad keys never compose).
    @Test func modifiedKeypadKeysUseTheNumericCharacter() {
        let application = KeyEncodingOptions(applicationKeypad: true)
        #expect(Self.encode(.digit5, [.shift], application) == [0x35])
        #expect(Self.encode(.digit1, [.leftOption], application) == [0x1B, 0x31])
        #expect(Self.encode(.digit1, [.rightOption], application) == [0x1B, 0x31])
        #expect(Self.encode(.digit1, [.rightOption], KeyEncodingOptions(optionAsMeta: .off)) == [0x1B, 0x31])
        #expect(Self.encode(.digit2, [.control], application) == [0x00])
        #expect(Self.encode(.minus, [.control], application) == [0x1F])
        #expect(Self.encode(.plus, [.control], application) == [0x2B])
        #expect(Self.encode(.enter, [.shift], application) == [0x0D])
        #expect(Self.encode(.enter, [.leftOption], application) == [0x1B, 0x0D])
        #expect(Self.encode(.enter, [.command], application) == [])
    }
}
