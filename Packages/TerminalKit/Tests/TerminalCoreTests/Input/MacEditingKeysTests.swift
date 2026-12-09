@testable import TerminalCore
import Testing

/// FIXBASICS (BASICS2 bug 4): the Mac's line-editing keys send what Terminal.app sends by default, whatever the cursor
/// mode and the Option as Meta setting; any other modifier keeps the xterm encoding.
struct MacEditingKeysTests {
    private static let esc: UInt8 = 0x1B

    private func encode(_ key: KeyCode, _ modifiers: KeyModifiers, cursor: Bool = false, meta: OptionAsMeta = .off)
        -> [UInt8]
    {
        let options = KeyEncodingOptions(applicationCursorKeys: cursor, optionAsMeta: meta)
        return KeyEncoder.encode(KeyEvent(key: key, modifiers: modifiers), options: options)
    }

    @Test(arguments: [KeyModifiers.leftOption, .rightOption], [false, true])
    func optionArrowsMoveByWordAndOptionBackspaceDeletesAWord(option: KeyModifiers, cursor: Bool) {
        for meta in OptionAsMeta.allCases {
            #expect(encode(.left, option, cursor: cursor, meta: meta) == [Self.esc, UInt8(ascii: "b")])
            #expect(encode(.right, option, cursor: cursor, meta: meta) == [Self.esc, UInt8(ascii: "f")])
            #expect(encode(.backspace, option, cursor: cursor, meta: meta) == [Self.esc, 0x7F])
        }
    }

    @Test func commandArrowsGoToTheLineEndsAndCommandBackspaceDeletesToItsStart() {
        #expect(encode(.left, .command) == [0x01])
        #expect(encode(.right, .command) == [0x05])
        #expect(encode(.backspace, .command) == [0x15])
    }

    @Test func otherCombinationsKeepTheirEncoding() {
        #expect(encode(.left, [.leftOption, .shift]) == Array("\u{1B}[1;4D".utf8))
        #expect(encode(.up, .leftOption) == Array("\u{1B}[1;3A".utf8))
        #expect(encode(.left, [.command, .shift]).isEmpty)
        #expect(encode(.up, .command).isEmpty)
        #expect(encode(.character("w"), .command).isEmpty)
    }
}
