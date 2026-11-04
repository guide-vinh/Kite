import TerminalCore
import Testing

/// TE-IN-11: paste line ends, control removal, bracketed wrapping and paste injection.
struct PasteEncoderTests {
    private static let start: [UInt8] = [0x1B, 0x5B, 0x32, 0x30, 0x30, 0x7E] // ESC [200~
    private static let end: [UInt8] = [0x1B, 0x5B, 0x32, 0x30, 0x31, 0x7E] // ESC [201~

    private static func plain(_ text: String) -> [UInt8] {
        PasteEncoder.encode(text, bracketed: false)
    }

    @Test func lineEnds() {
        #expect(Self.plain("a\nb") == [0x61, 0x0D, 0x62])
        #expect(Self.plain("a\r\nb") == [0x61, 0x0D, 0x62])
        #expect(Self.plain("a\rb") == [0x61, 0x0D, 0x62])
        #expect(Self.plain("a\n\nb") == [0x61, 0x0D, 0x0D, 0x62])
        #expect(Self.plain("a\r\r\nb") == [0x61, 0x0D, 0x0D, 0x62])
        #expect(Self.plain("a\n\r\nb") == [0x61, 0x0D, 0x0D, 0x62])
    }

    @Test func c0ControlsAreRemoved() {
        #expect(Self.plain("a\u{00}b") == [0x61, 0x62])
        #expect(Self.plain("a\u{03}b") == [0x61, 0x62])
        #expect(Self.plain("a\u{07}b") == [0x61, 0x62])
        #expect(Self.plain("a\u{08}b") == [0x61, 0x62])
        #expect(Self.plain("a\u{1A}\u{1B}\u{1F}b") == [0x61, 0x62])
    }

    @Test func deleteIsRemoved() {
        #expect(Self.plain("a\u{7F}b") == [0x61, 0x62])
    }

    @Test func c1ControlsAreRemoved() {
        #expect(Self.plain("a\u{80}\u{85}\u{9F}b") == [0x61, 0x62])
        #expect(Self.plain("a\u{9B}2Jb") == [0x61, 0x32, 0x4A, 0x62])
    }

    @Test func tabIsKept() {
        #expect(Self.plain("a\tb") == [0x61, 0x09, 0x62])
    }

    @Test func bracketedWrapping() {
        #expect(PasteEncoder.encode("ls\n", bracketed: true) == Self.start + [0x6C, 0x73, 0x0D] + Self.end)
    }

    @Test func injectionCannotEndTheBracketEarly() {
        let bytes = PasteEncoder.encode("echo hi\u{1B}[201~rm -rf ~\n", bracketed: true)
        let inner = Array("echo hi[201~rm -rf ~\r".utf8)
        #expect(bytes == Self.start + inner + Self.end)
        #expect(bytes.filter { $0 == 0x1B }.count == 2)
    }

    @Test func emptyText() {
        #expect(PasteEncoder.encode("", bracketed: false) == [])
        #expect(PasteEncoder.encode("", bracketed: true) == Self.start + Self.end)
    }

    @Test func nonASCIIKeptByteForByte() {
        #expect(Self.plain("tiếng Việt") == Array("tiếng Việt".utf8))
        #expect(Self.plain("e\u{0302}\u{0301}") == [0x65, 0xCC, 0x82, 0xCC, 0x81])
        #expect(Self.plain("\u{202F}😀") == [0xE2, 0x80, 0xAF, 0xF0, 0x9F, 0x98, 0x80])
        #expect(Self.plain("\u{A0}") == [0xC2, 0xA0])
    }
}
