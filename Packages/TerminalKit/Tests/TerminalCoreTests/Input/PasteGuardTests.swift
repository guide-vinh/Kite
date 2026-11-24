import TerminalCore
import Testing

/// `PasteGuard` (brief T11 A8, TE-IN-11, Q11): when a paste is confirmed first, its line count, and the size cap.
struct PasteGuardTests {
    @Test func singleLineWithoutBreakIsNotAsked() {
        #expect(!PasteGuard.needsConfirmation(text: "ls -la", bracketed: false))
        #expect(!PasteGuard.needsConfirmation(text: "", bracketed: false))
        #expect(!PasteGuard.needsConfirmation(text: "tiếng Việt\t👍🏽", bracketed: false))
    }

    @Test func everyKindOfLineBreakIsAskedWhenNotBracketed() {
        for text in ["a\nb", "a\rb", "a\r\nb", "a\u{2028}b", "a\u{2029}b", "ls\n", "\n"] {
            #expect(PasteGuard.needsConfirmation(text: text, bracketed: false))
        }
    }

    @Test func bracketedPasteIsNeverAsked() {
        for text in ["a\nb\nc", "rm -rf ~\n", "a\u{2028}b"] {
            #expect(!PasteGuard.needsConfirmation(text: text, bracketed: true))
        }
    }

    @Test func otherControlsAreNotLineBreaks() {
        #expect(!PasteGuard.needsConfirmation(text: "a\u{0B}b\u{0C}c\u{85}d", bracketed: false))
    }

    @Test func lineCount() {
        #expect(PasteGuard.lineCount(of: "") == 0)
        #expect(PasteGuard.lineCount(of: "one") == 1)
        #expect(PasteGuard.lineCount(of: "one\n") == 1)
        #expect(PasteGuard.lineCount(of: "a\nb") == 2)
        #expect(PasteGuard.lineCount(of: "a\nb\n") == 2)
        #expect(PasteGuard.lineCount(of: "a\r\nb\r\nc") == 3)
        #expect(PasteGuard.lineCount(of: "a\r\rb") == 3)
        #expect(PasteGuard.lineCount(of: "a\n\r\nb") == 3)
        #expect(PasteGuard.lineCount(of: "a\u{2028}b\u{2029}c\rd") == 4)
        #expect(PasteGuard.lineCount(of: "\n") == 1)
    }

    /// Step 50 A13: 8 MiB (was 512 KiB), inclusive.
    @Test func sizeCapIs8MiBAndInclusive() {
        #expect(TerminalLimits.maxPasteBytes == 8 * 1024 * 1024)
        #expect(!PasteGuard.isTooLarge(encodedByteCount: 0))
        #expect(!PasteGuard.isTooLarge(encodedByteCount: 512 * 1024 + 1), "the old cap's first refused size")
        #expect(!PasteGuard.isTooLarge(encodedByteCount: 8 * 1024 * 1024))
        #expect(PasteGuard.isTooLarge(encodedByteCount: 8 * 1024 * 1024 + 1))
    }

    @Test func capIsCheckedOnEncodedBytes() {
        // 3 UTF-8 bytes each: 2 below the cap in UTF-8, over it once the 12 bracket bytes are added (step 50 A13: the
        // count follows the 8 MiB cap; it was 200 000 letters for 512 KiB).
        let count = TerminalLimits.maxPasteBytes / 3
        let text = String(repeating: "ế", count: count)
        let encoded = PasteEncoder.encode(text, bracketed: true)
        #expect(encoded.count == 3 * count + 12)
        #expect(!PasteGuard.isTooLarge(encodedByteCount: text.utf8.count))
        #expect(PasteGuard.isTooLarge(encodedByteCount: encoded.count))
    }
}
