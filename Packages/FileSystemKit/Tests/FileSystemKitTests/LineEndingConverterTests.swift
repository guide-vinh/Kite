import CoreKit
@testable import FileSystemKit
import Testing

struct LineEndingConverterTests {
    @Test(arguments: [
        ("", LineEnding.lf),
        ("one line", .lf),
        ("a\nb", .lf),
        ("a\r\nb\r\n", .crlf),
        ("a\rb", .cr),
        ("trailing\r", .cr),
        ("a\r\nb\n", .mixed),
        ("a\rb\n", .mixed),
        ("a\r\nb\rc", .mixed),
    ])
    func detects(text: String, expected: LineEnding) {
        #expect(LineEndingConverter.detect(in: text) == expected)
    }

    @Test(arguments: ["a\nb\n", "a\r\nb\r\n", "a\rb\r", "a\r\nb\nc\rd", "", "x\r\n\r\n🪁\r\n"])
    func normalizeThenDenormalizeRoundTrips(raw: String) {
        let ending = LineEndingConverter.detect(in: raw)
        let normalized = LineEndingConverter.normalize(raw, from: ending)
        if ending != .mixed {
            #expect(!normalized.utf8.contains(UInt8(ascii: "\r")))
        }
        let restored = LineEndingConverter.denormalize(normalized, to: ending)
        #expect(Array(restored.utf8) == Array(raw.utf8))
    }

    @Test func mixedTextIsNeverConverted() {
        let text = "a\r\nb\nc"
        #expect(LineEndingConverter.normalize(text, from: .mixed) == text)
        #expect(LineEndingConverter.denormalize(text, to: .mixed) == text)
    }

    @Test func newLinesAddedInTheEditorFollowTheFileKind() {
        #expect(Array(LineEndingConverter.denormalize("a\nb\n", to: .crlf).utf8) == Array("a\r\nb\r\n".utf8))
        #expect(LineEndingConverter.denormalize("a\nb", to: .cr) == "a\rb")
    }
}
