import TerminalCore
import Testing

/// TE-IN-06 rule 8: Option as Meta per setting and Option side. The layout's composed text is the US one
/// (Option-b = "∫", Option-Shift-b = "ı").
struct KeyEncoderOptionAsMetaTests {
    enum Input: String, Sendable, CaseIterable {
        case letterB, shiftB, controlA, enter, backspace

        func event(side: KeyModifiers) -> KeyEvent {
            switch self {
            case .letterB: KeyEvent(key: .character("b"), modifiers: side, text: "∫")
            case .shiftB: KeyEvent(key: .character("B"), modifiers: side.union(.shift), text: "ı")
            case .controlA: KeyEvent(key: .character("a"), modifiers: side.union(.control), text: "\u{01}")
            case .enter: KeyEvent(key: .enter, modifiers: side)
            case .backspace: KeyEvent(key: .backspace, modifiers: side)
            }
        }
    }

    struct Row: Sendable, CustomTestStringConvertible {
        let setting: OptionAsMeta
        let rightSide: Bool
        let input: Input
        let expected: [UInt8]

        init(_ setting: OptionAsMeta, _ side: String, _ input: Input, _ expected: [UInt8]) {
            self.setting = setting
            rightSide = side == "R"
            self.input = input
            self.expected = expected
        }

        var testDescription: String {
            "\(setting) \(rightSide ? "right" : "left") \(input)"
        }
    }

    /// Meta: ESC + base character / Control byte / normal bytes. Composing side: the text as given, except that
    /// Control wins over the composing side (Ctrl `a` → 0x01, fix round 1).
    static let rows: [Row] = [
        Row(.off, "L", .letterB, [0xE2, 0x88, 0xAB]), Row(.off, "R", .letterB, [0xE2, 0x88, 0xAB]),
        Row(.off, "L", .shiftB, [0xC4, 0xB1]), Row(.off, "R", .shiftB, [0xC4, 0xB1]),
        Row(.off, "L", .controlA, [0x01]), Row(.off, "R", .controlA, [0x01]),
        Row(.off, "L", .enter, [0x0D]), Row(.off, "R", .enter, [0x0D]),
        Row(.off, "L", .backspace, [0x1B, 0x7F]), Row(.off, "R", .backspace, [0x1B, 0x7F]), // FIXBASICS: ⌥⌫.
        Row(.left, "L", .letterB, [0x1B, 0x62]), Row(.left, "R", .letterB, [0xE2, 0x88, 0xAB]),
        Row(.left, "L", .shiftB, [0x1B, 0x42]), Row(.left, "R", .shiftB, [0xC4, 0xB1]),
        Row(.left, "L", .controlA, [0x1B, 0x01]), Row(.left, "R", .controlA, [0x01]),
        Row(.left, "L", .enter, [0x1B, 0x0D]), Row(.left, "R", .enter, [0x0D]),
        Row(.left, "L", .backspace, [0x1B, 0x7F]), Row(.left, "R", .backspace, [0x1B, 0x7F]),
        Row(.right, "L", .letterB, [0xE2, 0x88, 0xAB]), Row(.right, "R", .letterB, [0x1B, 0x62]),
        Row(.right, "L", .shiftB, [0xC4, 0xB1]), Row(.right, "R", .shiftB, [0x1B, 0x42]),
        Row(.right, "L", .controlA, [0x01]), Row(.right, "R", .controlA, [0x1B, 0x01]),
        Row(.right, "L", .enter, [0x0D]), Row(.right, "R", .enter, [0x1B, 0x0D]),
        Row(.right, "L", .backspace, [0x1B, 0x7F]), Row(.right, "R", .backspace, [0x1B, 0x7F]),
        Row(.both, "L", .letterB, [0x1B, 0x62]), Row(.both, "R", .letterB, [0x1B, 0x62]),
        Row(.both, "L", .shiftB, [0x1B, 0x42]), Row(.both, "R", .shiftB, [0x1B, 0x42]),
        Row(.both, "L", .controlA, [0x1B, 0x01]), Row(.both, "R", .controlA, [0x1B, 0x01]),
        Row(.both, "L", .enter, [0x1B, 0x0D]), Row(.both, "R", .enter, [0x1B, 0x0D]),
        Row(.both, "L", .backspace, [0x1B, 0x7F]), Row(.both, "R", .backspace, [0x1B, 0x7F]),
    ]

    @Test(arguments: rows)
    func optionAsMeta(row: Row) {
        let options = KeyEncodingOptions(optionAsMeta: row.setting)
        let event = row.input.event(side: row.rightSide ? .rightOption : .leftOption)
        #expect(KeyEncoder.encode(event, options: options) == row.expected)
    }

    @Test func tableCoversEveryCombination() {
        #expect(Self.rows.count == 40)
        #expect(Self.rows.count == OptionAsMeta.allCases.count * 2 * Input.allCases.count)
        #expect(Set(Self.rows.map(\.testDescription)).count == Self.rows.count)
    }

    @Test func defaultIsLeftOptionAsMeta() {
        #expect(KeyEncodingOptions.default.optionAsMeta == .left)
    }

    /// Q3 default: left Option `b` → ESC b; right Option `b` composes "∫".
    @Test func defaultOptionsSplitTheSides() {
        let left = KeyEvent(key: .character("b"), modifiers: .leftOption, text: "∫")
        let right = KeyEvent(key: .character("b"), modifiers: .rightOption, text: "∫")
        #expect(KeyEncoder.encode(left, options: .default) == [0x1B, 0x62])
        #expect(KeyEncoder.encode(right, options: .default) == [0xE2, 0x88, 0xAB])
    }

    /// Composing side with a dead key (nil or empty text) sends nothing.
    @Test func deadKeyOnTheComposingSideSendsNothing() {
        let nilText = KeyEvent(key: .character("e"), modifiers: .rightOption, text: nil)
        let emptyText = KeyEvent(key: .character("e"), modifiers: .rightOption, text: "")
        #expect(KeyEncoder.encode(nilText, options: .default) == [])
        #expect(KeyEncoder.encode(emptyText, options: .default) == [])
    }

    /// Both Option keys held: Meta when the setting enables either side.
    @Test func bothOptionKeysHeld() {
        let event = KeyEvent(key: .character("b"), modifiers: .anyOption, text: "∫")
        #expect(KeyEncoder.encode(event, options: KeyEncodingOptions(optionAsMeta: .left)) == [0x1B, 0x62])
        #expect(KeyEncoder.encode(event, options: KeyEncodingOptions(optionAsMeta: .right)) == [0x1B, 0x62])
        #expect(KeyEncoder.encode(event, options: KeyEncodingOptions(optionAsMeta: .off)) == [0xE2, 0x88, 0xAB])
    }

    /// Control on the composing side, character with no Control code: rule 7's fallback sends `text` (no ESC);
    /// nothing when `text` is nil (fix round 1).
    @Test func composingSideControlOnUnmappedCharacterSendsText() {
        let right = KeyEvent(key: .character("1"), modifiers: [.rightOption, .control], text: "1")
        let offLeft = KeyEvent(key: .character("é"), modifiers: [.leftOption, .control], text: "é")
        let noText = KeyEvent(key: .character("1"), modifiers: [.rightOption, .control], text: nil)
        #expect(KeyEncoder.encode(right, options: .default) == [0x31])
        #expect(KeyEncoder.encode(offLeft, options: KeyEncodingOptions(optionAsMeta: .off)) == [0xC3, 0xA9])
        #expect(KeyEncoder.encode(noText, options: .default) == [])
    }

    /// Composing side + Control on a mapped character ignores the composed text: right Option + Ctrl `c` → 0x03.
    @Test func composingSideControlIgnoresComposedText() {
        let event = KeyEvent(key: .character("c"), modifiers: [.rightOption, .control], text: "ç")
        #expect(KeyEncoder.encode(event, options: .default) == [0x03])
    }

    /// Meta + Control on a character with no Control code: Control dropped, ESC + base character (fix round 1).
    @Test func metaControlOnUnmappedCharacterSendsEscapeAndBase() {
        let event = KeyEvent(key: .character("1"), modifiers: [.leftOption, .control], text: "1")
        #expect(KeyEncoder.encode(event, options: .default) == [0x1B, 0x31])
    }

    /// Meta + Shift+Tab / Escape: ESC + their normal bytes.
    @Test func metaOnTabAndEscape() {
        let shiftTab = KeyEvent(key: .tab, modifiers: [.leftOption, .shift])
        #expect(KeyEncoder.encode(shiftTab, options: .default) == Array("\u{1B}\u{1B}[Z".utf8))
        #expect(KeyEncoder.encode(KeyEvent(key: .tab, modifiers: .leftOption), options: .default) == [0x1B, 0x09])
        #expect(KeyEncoder.encode(KeyEvent(key: .escape, modifiers: .leftOption), options: .default) == [0x1B, 0x1B])
    }
}
