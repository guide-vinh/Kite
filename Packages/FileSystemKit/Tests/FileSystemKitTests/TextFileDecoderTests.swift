import CoreKit
@testable import FileSystemKit
import Foundation
import Testing

struct TextFileDecoderTests {
    private func decoded(_ bytes: [UInt8]) -> DecodedTextFile {
        TextFileDecoder.decode(Data(bytes))
    }

    private func utf16(_ text: String, bigEndian: Bool) -> [UInt8] {
        text.utf16.flatMap { unit -> [UInt8] in
            let high = UInt8(unit >> 8)
            let low = UInt8(unit & 0xFF)
            return bigEndian ? [high, low] : [low, high]
        }
    }

    @Test func utf8WithoutBOM() {
        let result = decoded(Array("héllo 👋\nworld".utf8))
        let format = TextFileFormat(encoding: .utf8, hasByteOrderMark: false, lineEnding: .lf)
        #expect(result == .text("héllo 👋\nworld", format))
    }

    /// UX2 binary check: an XcodeGen `project.yml` (UTF-8, quotes, colons, indentation) is text.
    @Test func yamlIsText() {
        let yaml = "name: Kite\noptions:\n  deploymentTarget:\n    macOS: \"14.0\"\ntargets:\n  Kite:\n    type: application\n"
        let format = TextFileFormat(encoding: .utf8, hasByteOrderMark: false, lineEnding: .lf)
        #expect(decoded(Array(yaml.utf8)) == .text(yaml, format))
    }

    @Test func utf8WithBOMDropsTheMark() {
        let result = decoded([0xEF, 0xBB, 0xBF] + Array("a\nb".utf8))
        let format = TextFileFormat(encoding: .utf8, hasByteOrderMark: true, lineEnding: .lf)
        #expect(result == .text("a\nb", format))
    }

    @Test func utf16LittleEndianWithBOM() {
        let result = decoded([0xFF, 0xFE] + utf16("xin chào 🪁\r\n", bigEndian: false))
        let format = TextFileFormat(encoding: .utf16LittleEndian, hasByteOrderMark: true, lineEnding: .crlf)
        #expect(result == .text("xin chào 🪁\n", format))
    }

    @Test func utf16BigEndianWithBOM() {
        let result = decoded([0xFE, 0xFF] + utf16("kite", bigEndian: true))
        let format = TextFileFormat(encoding: .utf16BigEndian, hasByteOrderMark: true, lineEnding: .lf)
        #expect(result == .text("kite", format))
    }

    @Test func utf16WithoutBOMIsBinary() {
        #expect(decoded(utf16("kite", bigEndian: false)) == .binary)
    }

    @Test func nulByteInSampleIsBinary() {
        #expect(decoded(Array("abc".utf8) + [0x00] + Array("def".utf8)) == .binary)
    }

    @Test func nulByteAfterSampleIsDecodedAsText() {
        let bytes = [UInt8](repeating: UInt8(ascii: "a"), count: TextFileSniffing.sampleSize) + [0x00]
        guard case let .text(text, _) = decoded(bytes) else {
            Issue.record("expected text")
            return
        }
        #expect(text.utf8.count == TextFileSniffing.sampleSize + 1)
    }

    @Test func invalidUTF8IsBinary() {
        #expect(decoded([0x61, 0xC3, 0x28, 0x62]) == .binary)
        #expect(decoded([0xFF, 0xFF, 0x61]) == .binary)
    }

    @Test func unpairedSurrogateInUTF16IsBinary() {
        #expect(decoded([0xFF, 0xFE, 0x00, 0xD8, 0x61, 0x00]) == .binary)
    }

    @Test func oddLengthUTF16IsBinary() {
        #expect(decoded([0xFF, 0xFE, 0x61, 0x00, 0x62]) == .binary)
    }

    @Test func emptyFileIsUTF8WithLF() {
        let format = TextFileFormat(encoding: .utf8, hasByteOrderMark: false, lineEnding: .lf)
        #expect(decoded([]) == .text("", format))
    }

    @Test(arguments: [
        ("a\nb\n", LineEnding.lf, "a\nb\n"),
        ("a\r\nb\r\n", LineEnding.crlf, "a\nb\n"),
        ("a\rb\r", LineEnding.cr, "a\nb\n"),
        ("a\r\nb\nc", LineEnding.mixed, "a\r\nb\nc"),
        ("no break", LineEnding.lf, "no break"),
    ])
    func lineEndingsAreDetectedAndNormalized(raw: String, ending: LineEnding, normalized: String) {
        let format = TextFileFormat(encoding: .utf8, hasByteOrderMark: false, lineEnding: ending)
        #expect(decoded(Array(raw.utf8)) == .text(normalized, format))
    }
}
