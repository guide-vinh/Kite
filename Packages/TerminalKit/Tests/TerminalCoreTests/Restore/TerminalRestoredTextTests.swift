@testable import TerminalCore
import Testing

/// The restore's sanitizer and fed bytes (brief 49 Peer 5, FR-TERM-25): every control class goes, `\n` stays and
/// becomes `\r\n`, the separator is our own dim line, and a saved text full of sequences does nothing when fed.
struct TerminalRestoredTextTests {
    private static let esc = "\u{1B}"
    private static let label = "Restored 11 Nov 2026 at 09:41"

    @Test(arguments: [0x00, 0x07, 0x08, 0x09, 0x0B, 0x0C, 0x0D, 0x1B, 0x1F, 0x7F, 0x80, 0x84, 0x9B, 0x9D, 0x9F])
    func everyControlCharacterIsRemoved(value: UInt32) throws {
        let scalar = try #require(Unicode.Scalar(value))
        let text = "a" + String(Character(scalar)) + "b"
        #expect(TerminalRestoredText.sanitized(text) == "ab")
    }

    @Test func lineFeedsAndPrintableTextStay() {
        let text = "Tiếng Việt\n日本語 👩‍💻\n\nend\u{A0}"
        #expect(TerminalRestoredText.sanitized(text) == text)
        #expect(TerminalRestoredText.sanitized("a\nb", keepsLineFeeds: false) == "ab")
    }

    @Test func bytesUseCRLFAndEndWithTheDimSeparator() {
        let bytes = TerminalRestoredText.bytes(of: "one\r\ntwo\n", separatorLabel: Self.label)
        let expected = "one\r\ntwo\r\n\r\n" + "\(Self.esc)[2m\(Self.label)\(Self.esc)[0m\r\n"
        #expect(bytes == Array(expected.utf8))
    }

    @Test func emptyTextGivesNoBytesAndNoSeparator() {
        #expect(TerminalRestoredText.bytes(of: "", separatorLabel: Self.label).isEmpty)
        #expect(TerminalRestoredText.bytes(of: "\u{1B}\u{07}\r", separatorLabel: Self.label).isEmpty)
    }

    @Test func aLabelWithControlsIsSanitizedToo() {
        let bytes = TerminalRestoredText.bytes(of: "x", separatorLabel: "Re\u{1B}]0;t\u{07}stored\nnow")
        #expect(bytes == Array("x\r\n\(Self.esc)[2mRe]0;tstorednow\(Self.esc)[0m\r\n".utf8))
    }

    /// A saved text that holds OSC 52, a title, a link, BEL and shell-integration marks: fed, none of them acts.
    @Test func sequencesInTheSavedTextHaveNoEffectWhenFed() {
        let hostile = [
            "\(Self.esc)]52;c;aGVsbG8=\u{07}clip",
            "\(Self.esc)]0;owned title\u{07}title",
            "\(Self.esc)]8;;https://example.invalid\u{07}link\(Self.esc)]8;;\u{07}",
            "bell\u{07}\u{07}",
            "\(Self.esc)]133;A\u{07}\(Self.esc)]633;E;rm -rf x;nonce\u{07}mark",
            "\u{9B}31mC1 CSI\u{9D}0;c1 title\u{9C}",
        ].joined(separator: "\n")
        let configuration = TerminalEmulatorConfiguration(clipboardWritePolicy: .allow)
        var emulator = TerminalEmulator(columns: 60, rows: 12, configuration: configuration)
        emulator.feed(TerminalRestoredText.bytes(of: hostile, separatorLabel: Self.label))
        let changes = emulator.takeHostChanges()
        #expect(changes.clipboardWrite == nil)
        #expect(changes.title == nil)
        #expect(emulator.title.isEmpty)
        #expect(changes.bellCount == 0)
        #expect(changes.shellIntegrationPayloads.isEmpty)
        #expect(emulator.screen.shellPromptRecords().isEmpty)
        #expect(emulator.takeReplies().isEmpty)
        let reader = TerminalBufferReader(screen: emulator.screen)
        for number in reader.lineRange {
            let line = reader.line(number)
            for column in 0 ..< reader.columns {
                #expect(line?.hyperlink(at: column) == nil)
            }
        }
        let text = emulator.screen.normalBufferPlainText(maxLines: 100, maxBytes: 10000)
        #expect(text.hasSuffix(Self.label))
        #expect(text.contains("]52;c;aGVsbG8=clip"))
    }

    @Test func theSeparatorIsTheLastLineAndTheCursorStartsBelowIt() {
        var emulator = TerminalEmulator(columns: 40, rows: 6)
        emulator.feed(TerminalRestoredText.bytes(of: "old output", separatorLabel: Self.label))
        #expect(emulator.screen.cursor.row == 2)
        #expect(emulator.screen.cursor.column == 0)
        let separator = emulator.screen.row(at: 1)
        let style = emulator.style(of: separator.cells[0])
        #expect(style.attributes.contains(.dim))
        let reset = emulator.screen.row(at: 2)
        #expect(!emulator.style(of: reset.cells[0]).attributes.contains(.dim))
    }
}
