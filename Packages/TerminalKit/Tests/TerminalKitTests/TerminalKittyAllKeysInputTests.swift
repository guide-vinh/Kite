import AppKit
@testable import TerminalKit
import Testing

/// `CSI > 31 u` (all enhancements, report-all-keys + report-text): text keys become CSI-u events carrying the text.
/// These pin SwiftTerm's encoding so a change shows up, and check the two input fixes keep the mode's encoding.
@MainActor
struct TerminalKittyAllKeysInputTests {
    private static let noReplacement = NSRange(location: NSNotFound, length: 0)

    private func bytes(_ body: (TerminalInputHarness) throws -> Void) throws -> String {
        let harness = try TerminalInputHarness(mode: .kittyThirtyOne)
        try body(harness)
        return String(decoding: harness.bytes, as: UTF8.self)
    }

    @Test func telexReplacementIsAKeyEventCarryingTheText() throws {
        let sent = try bytes { harness in
            try harness.play(OpenKeyPushSequences.physical("a"), builder: .appKit)
            try harness.play(OpenKeyStep.replacement(deleting: 1, with: "â", fixBrowser: false), builder: .appKit)
        }
        // "a"; Backspace; key U+00E2 with base-layout key "a" (virtual key 0) and text U+00E2.
        #expect(sent == "\u{1B}[97;;97u\u{1B}[127u\u{1B}[226::97;;226u")
    }

    @Test func multiCharacterReplacementIsATextOnlyEvent() throws {
        let sent = try bytes { try $0.keyDown("iế") }
        #expect(sent == "\u{1B}[0;;105:7871u")
    }

    @Test func attributedStringIsEncodedLikeAPlainString() throws {
        let attributed = try bytes { $0.view.insertText(
            NSAttributedString(string: "ế"),
            replacementRange: Self.noReplacement
        ) }
        let plain = try bytes { $0.view.insertText("ế", replacementRange: Self.noReplacement) }
        #expect(!attributed.isEmpty)
        #expect(attributed == plain)
    }

    @Test func pressAndHoldSendsTheModesBackspaceBeforeTheText() throws {
        let sent = try bytes { harness in
            harness.view.insertText("a", replacementRange: Self.noReplacement)
            harness.feed("a")
            harness.view.insertText("â", replacementRange: NSRange(location: 0, length: 1))
        }
        #expect(sent == "\u{1B}[0;;97u\u{1B}[127u\u{1B}[0;;226u")
    }
}
