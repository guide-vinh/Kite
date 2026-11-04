import TerminalCore
import Testing

/// Rule 10: plain text goes out as UTF-8 exactly as given (no normalisation, no trimming).
struct KeyEncoderPlainTextTests {
    private static func encode(_ base: Character, _ text: String?, _ modifiers: KeyModifiers = []) -> [UInt8] {
        KeyEncoder.encode(KeyEvent(key: .character(base), modifiers: modifiers, text: text), options: .default)
    }

    @Test func ascii() {
        #expect(Self.encode("a", "a") == [0x61])
        #expect(Self.encode(" ", " ") == [0x20])
        #expect(Self.encode("~", "~") == [0x7E])
    }

    @Test func nilTextSendsTheBaseCharacter() {
        #expect(Self.encode("q", nil) == [0x71])
        #expect(Self.encode("Q", nil, [.shift]) == [0x51])
    }

    @Test func precomposedVietnamese() {
        #expect(Self.encode("e", "ế") == [0xE1, 0xBA, 0xBF])
    }

    @Test func decomposedTextIsSentAsIs() {
        #expect(Self.encode("e", "e\u{0302}\u{0301}") == [0x65, 0xCC, 0x82, 0xCC, 0x81])
    }

    @Test func multiScalarCommitGoesOutUnchanged() {
        #expect(Self.encode("i", "iế") == [0x69, 0xE1, 0xBA, 0xBF])
    }

    @Test func shiftWithUppercaseVietnamese() {
        #expect(Self.encode("E", "Ế", [.shift]) == [0xE1, 0xBA, 0xBE])
    }

    @Test func narrowNoBreakSpace() {
        #expect(Self.encode("\u{202F}", "\u{202F}") == [0xE2, 0x80, 0xAF])
    }

    @Test func textIsNotTrimmed() {
        #expect(Self.encode("a", " a ") == [0x20, 0x61, 0x20])
    }

    /// Text wins over the base character when both are given.
    @Test func textWinsOverBaseCharacter() {
        #expect(Self.encode("a", "â") == [0xC3, 0xA2])
    }
}
