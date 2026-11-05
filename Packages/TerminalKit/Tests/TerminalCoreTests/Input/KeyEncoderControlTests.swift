import TerminalCore
import Testing

/// TE-IN-04 rule 7: Control on text keys, from the base character, Shift ignored.
struct KeyEncoderControlTests {
    /// (letter, expected control byte), written out a–z.
    static let letters: [(Character, UInt8)] = [
        ("a", 0x01), ("b", 0x02), ("c", 0x03), ("d", 0x04), ("e", 0x05), ("f", 0x06), ("g", 0x07),
        ("h", 0x08), ("i", 0x09), ("j", 0x0A), ("k", 0x0B), ("l", 0x0C), ("m", 0x0D), ("n", 0x0E),
        ("o", 0x0F), ("p", 0x10), ("q", 0x11), ("r", 0x12), ("s", 0x13), ("t", 0x14), ("u", 0x15),
        ("v", 0x16), ("w", 0x17), ("x", 0x18), ("y", 0x19), ("z", 0x1A),
    ]

    /// Every symbol and digit of rule 7 with its expected byte.
    static let symbols: [(Character, UInt8)] = [
        ("@", 0x00), (" ", 0x00), ("2", 0x00),
        ("[", 0x1B), ("3", 0x1B),
        ("\\", 0x1C), ("4", 0x1C),
        ("]", 0x1D), ("5", 0x1D),
        ("^", 0x1E), ("6", 0x1E),
        ("_", 0x1F), ("/", 0x1F), ("-", 0x1F), ("7", 0x1F),
        ("?", 0x7F), ("8", 0x7F),
    ]

    private static func control(_ base: Character, _ extra: KeyModifiers = [], text: String? = nil) -> [UInt8] {
        let event = KeyEvent(key: .character(base), modifiers: extra.union(.control), text: text)
        return KeyEncoder.encode(event, options: .default)
    }

    @Test func lowercaseLetters() {
        #expect(Self.letters.count == 26)
        for (letter, byte) in Self.letters {
            #expect(Self.control(letter) == [byte], "\(letter)")
        }
    }

    @Test func uppercaseBaseLetters() {
        for (letter, byte) in Self.letters {
            let upper = Character(letter.uppercased())
            #expect(Self.control(upper) == [byte], "\(upper)")
        }
    }

    /// Control+Shift+letter = Control+letter (base character has Shift applied, Shift itself is ignored).
    @Test func controlShiftLetterEqualsControlLetter() {
        for (letter, byte) in Self.letters {
            let upper = Character(letter.uppercased())
            #expect(Self.control(upper, [.shift]) == [byte], "\(upper)")
        }
    }

    @Test func symbolsAndDigits() {
        for (symbol, byte) in Self.symbols {
            #expect(Self.control(symbol) == [byte], "\(symbol)")
            #expect(Self.control(symbol, [.shift]) == [byte], "shift \(symbol)")
        }
    }

    /// The layout's `text` is ignored when the base character has a Control code.
    @Test func controlCodeWinsOverText() {
        #expect(Self.control("c", text: "\u{03}") == [0x03])
        #expect(Self.control("c", text: "x") == [0x03])
    }

    /// Any other character: send `text` if present, else nothing.
    @Test func unmappedCharacterSendsTextOrNothing() {
        #expect(Self.control("1", text: "1") == [0x31])
        #expect(Self.control("1") == [])
        #expect(Self.control("é", text: "é") == [0xC3, 0xA9])
        #expect(Self.control("=", text: "") == [])
    }
}
