import TerminalCore
import Testing

/// TE-IN-04: arrows, Home and End × 8 modifier sets × DECCKM off/on (96 cases), literal expected bytes.
struct KeyEncoderCursorTests {
    struct Row: Sendable, CustomTestStringConvertible {
        let key: KeyCode
        let modifiers: KeyModifierCase
        let normal: String
        let application: String

        init(_ key: KeyCode, _ modifiers: KeyModifierCase, _ normal: String, _ application: String) {
            self.key = key
            self.modifiers = modifiers
            self.normal = normal
            self.application = application
        }

        /// A modified key: the same `CSI 1 ; m X` in both cursor modes.
        init(_ key: KeyCode, _ modifiers: KeyModifierCase, both: String) {
            self.init(key, modifiers, both, both)
        }

        var testDescription: String {
            "\(key) \(modifiers)"
        }
    }

    static let rows: [Row] = [
        Row(.up, .none, "\u{1B}[A", "\u{1B}OA"),
        Row(.up, .shift, both: "\u{1B}[1;2A"),
        Row(.up, .leftAlt, both: "\u{1B}[1;3A"),
        Row(.up, .rightAlt, both: "\u{1B}[1;3A"),
        Row(.up, .control, both: "\u{1B}[1;5A"),
        Row(.up, .shiftAlt, both: "\u{1B}[1;4A"),
        Row(.up, .shiftControl, both: "\u{1B}[1;6A"),
        Row(.up, .shiftAltControl, both: "\u{1B}[1;8A"),
        Row(.down, .none, "\u{1B}[B", "\u{1B}OB"),
        Row(.down, .shift, both: "\u{1B}[1;2B"),
        Row(.down, .leftAlt, both: "\u{1B}[1;3B"),
        Row(.down, .rightAlt, both: "\u{1B}[1;3B"),
        Row(.down, .control, both: "\u{1B}[1;5B"),
        Row(.down, .shiftAlt, both: "\u{1B}[1;4B"),
        Row(.down, .shiftControl, both: "\u{1B}[1;6B"),
        Row(.down, .shiftAltControl, both: "\u{1B}[1;8B"),
        Row(.right, .none, "\u{1B}[C", "\u{1B}OC"),
        Row(.right, .shift, both: "\u{1B}[1;2C"),
        Row(.right, .leftAlt, both: "\u{1B}f"), // FIXBASICS: Terminal.app's word right (`MacEditingKeys`).
        Row(.right, .rightAlt, both: "\u{1B}f"),
        Row(.right, .control, both: "\u{1B}[1;5C"),
        Row(.right, .shiftAlt, both: "\u{1B}[1;4C"),
        Row(.right, .shiftControl, both: "\u{1B}[1;6C"),
        Row(.right, .shiftAltControl, both: "\u{1B}[1;8C"),
        Row(.left, .none, "\u{1B}[D", "\u{1B}OD"),
        Row(.left, .shift, both: "\u{1B}[1;2D"),
        Row(.left, .leftAlt, both: "\u{1B}b"), // FIXBASICS: Terminal.app's word left.
        Row(.left, .rightAlt, both: "\u{1B}b"),
        Row(.left, .control, both: "\u{1B}[1;5D"),
        Row(.left, .shiftAlt, both: "\u{1B}[1;4D"),
        Row(.left, .shiftControl, both: "\u{1B}[1;6D"),
        Row(.left, .shiftAltControl, both: "\u{1B}[1;8D"),
        Row(.home, .none, "\u{1B}[H", "\u{1B}OH"),
        Row(.home, .shift, both: "\u{1B}[1;2H"),
        Row(.home, .leftAlt, both: "\u{1B}[1;3H"),
        Row(.home, .rightAlt, both: "\u{1B}[1;3H"),
        Row(.home, .control, both: "\u{1B}[1;5H"),
        Row(.home, .shiftAlt, both: "\u{1B}[1;4H"),
        Row(.home, .shiftControl, both: "\u{1B}[1;6H"),
        Row(.home, .shiftAltControl, both: "\u{1B}[1;8H"),
        Row(.end, .none, "\u{1B}[F", "\u{1B}OF"),
        Row(.end, .shift, both: "\u{1B}[1;2F"),
        Row(.end, .leftAlt, both: "\u{1B}[1;3F"),
        Row(.end, .rightAlt, both: "\u{1B}[1;3F"),
        Row(.end, .control, both: "\u{1B}[1;5F"),
        Row(.end, .shiftAlt, both: "\u{1B}[1;4F"),
        Row(.end, .shiftControl, both: "\u{1B}[1;6F"),
        Row(.end, .shiftAltControl, both: "\u{1B}[1;8F"),
    ]

    @Test func tableCoversEveryKeyAndModifierSetOnce() {
        #expect(Self.rows.count == 6 * KeyModifierCase.allCases.count)
        let pairs = Set(Self.rows.map { "\($0.key)|\($0.modifiers)" })
        #expect(pairs.count == Self.rows.count)
    }

    @Test(arguments: rows, [false, true])
    func cursorKey(row: Row, applicationCursorKeys: Bool) {
        let options = KeyEncodingOptions(applicationCursorKeys: applicationCursorKeys)
        let event = KeyEvent(key: row.key, modifiers: row.modifiers.modifiers)
        let expected = applicationCursorKeys ? row.application : row.normal
        #expect(KeyEncoder.encode(event, options: options) == Array(expected.utf8))
    }

    /// Either Option adds the Alt bit whatever `optionAsMeta` says: cursor keys never compose.
    @Test(arguments: OptionAsMeta.allCases)
    func optionAddsAltBitUnderEverySetting(setting: OptionAsMeta) {
        let options = KeyEncodingOptions(optionAsMeta: setting)
        for side in [KeyModifiers.leftOption, .rightOption] {
            let bytes = KeyEncoder.encode(KeyEvent(key: .up, modifiers: side), options: options)
            #expect(bytes == Array("\u{1B}[1;3A".utf8), "\(setting) \(side)")
        }
    }
}
