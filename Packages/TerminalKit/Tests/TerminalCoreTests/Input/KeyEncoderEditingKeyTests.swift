import TerminalCore
import Testing

/// TE-IN-04/05: Enter, Tab, Escape, Backspace, and ⌘ never sent.
struct KeyEncoderEditingKeyTests {
    private static func encode(
        _ key: KeyCode,
        _ modifiers: KeyModifiers = [],
        _ options: KeyEncodingOptions = .default
    ) -> [UInt8] {
        KeyEncoder.encode(KeyEvent(key: key, modifiers: modifiers), options: options)
    }

    @Test func enterWithNewLineModeOffAndOn() {
        #expect(Self.encode(.enter) == [0x0D])
        #expect(Self.encode(.enter, [], KeyEncodingOptions(newLineMode: true)) == [0x0D, 0x0A])
        #expect(Self.encode(.enter, [.shift]) == [0x0D])
        #expect(Self.encode(.enter, [.control]) == [0x0D])
    }

    @Test func tabAndShiftTab() {
        #expect(Self.encode(.tab) == [0x09])
        #expect(Self.encode(.tab, [.shift]) == Array("\u{1B}[Z".utf8))
    }

    @Test func escape() {
        #expect(Self.encode(.escape) == [0x1B])
    }

    @Test func backspaceEncodings() {
        #expect(Self.encode(.backspace) == [0x7F])
        #expect(Self.encode(.backspace, [], KeyEncodingOptions(backspace: .delete)) == [0x7F])
        #expect(Self.encode(.backspace, [], KeyEncodingOptions(backspace: .backspace)) == [0x08])
    }

    /// Control+Backspace sends the other encoding.
    @Test func controlBackspaceSendsTheOtherEncoding() {
        #expect(Self.encode(.backspace, [.control], KeyEncodingOptions(backspace: .delete)) == [0x08])
        #expect(Self.encode(.backspace, [.control], KeyEncodingOptions(backspace: .backspace)) == [0x7F])
        #expect(Self.encode(.backspace, [.control, .leftOption]) == [0x1B, 0x08])
    }

    @Test func defaultOptionsAreAllModesOff() {
        let options = KeyEncodingOptions.default
        #expect(options.applicationCursorKeys == false)
        #expect(options.applicationKeypad == false)
        #expect(options.newLineMode == false)
        #expect(options.backspace == .delete)
        #expect(options.forwardDelete == .vt220)
    }

    static let commandEvents: [KeyEvent] = [
        KeyEvent(key: .character("c"), modifiers: .command, text: "c"),
        KeyEvent(key: .character("v"), modifiers: [.command, .shift], text: "V"),
        KeyEvent(key: .character("b"), modifiers: [.command, .leftOption], text: "∫"),
        KeyEvent(key: .up, modifiers: .command),
        KeyEvent(key: .left, modifiers: [.command, .shift]),
        KeyEvent(key: .function(5), modifiers: .command),
        KeyEvent(key: .function(1), modifiers: [.command, .control]),
        KeyEvent(key: .enter, modifiers: .command),
        KeyEvent(key: .backspace, modifiers: [.command, .shift]), // ⌘⌫ alone is ⌃U (FIXBASICS, `MacEditingKeys`).
        KeyEvent(key: .pageUp, modifiers: .command),
        KeyEvent(key: .keypad(.digit1), modifiers: .command),
    ]

    @Test(arguments: commandEvents)
    func commandIsNeverSent(event: KeyEvent) {
        #expect(KeyEncoder.encode(event, options: .default) == [])
        let modes = KeyEncodingOptions(applicationCursorKeys: true, applicationKeypad: true, newLineMode: true)
        #expect(KeyEncoder.encode(event, options: modes) == [])
    }
}
