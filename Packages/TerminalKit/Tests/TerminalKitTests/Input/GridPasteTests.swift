import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// Paste (TE-IN-11, view side) from a private pasteboard: line ends become CR, and with mode 2004 the text is
/// bracketed with every ESC removed (an embedded `ESC [201~` cannot end the paste early).
@MainActor
struct GridPasteTests {
    private static func withPasteboard(_ body: (NSPasteboard) throws -> Void) throws {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("kite.test.\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        try body(pasteboard)
    }

    private static let pasteItem = NSMenuItem(
        title: "", action: #selector(TerminalGridView.paste(_:)), keyEquivalent: ""
    )

    /// Since T11 a multi-line paste without bracketed paste is confirmed first (Q11): a fake confirmer says yes.
    @Test func plainPasteTurnsNewlineIntoCR() async throws {
        let harness = try GridMouseHarness(confirmer: FakePasteConfirmer(answer: true))
        harness.pasteboard.setString("a\nb", forType: .string)
        #expect(harness.view.validateUserInterfaceItem(Self.pasteItem))
        let task = try #require(harness.view.paste(text: "a\nb"))
        await task.value
        #expect(harness.bytes == [0x61, 0x0D, 0x62])
    }

    @Test func bracketedPasteRemovesEmbeddedEscape() throws {
        try Self.withPasteboard { pasteboard in
            pasteboard.setString("x\u{1B}[201~rm -rf ~", forType: .string)
            let harness = try GridInputHarness(pasteboard: pasteboard)
            harness.feed("\u{1B}[?2004h")
            harness.view.paste(nil)
            #expect(harness.bytes == [
                0x1B, 0x5B, 0x32, 0x30, 0x30, 0x7E,
                0x78, 0x5B, 0x32, 0x30, 0x31, 0x7E, 0x72, 0x6D, 0x20, 0x2D, 0x72, 0x66, 0x20, 0x7E,
                0x1B, 0x5B, 0x32, 0x30, 0x31, 0x7E,
            ])
        }
    }

    @Test func emptyPasteboardSendsNothingAndDisablesPaste() throws {
        try Self.withPasteboard { pasteboard in
            let harness = try GridInputHarness(pasteboard: pasteboard)
            #expect(!harness.view.validateUserInterfaceItem(Self.pasteItem))
            harness.view.paste(nil)
            #expect(harness.bytes.isEmpty)
        }
    }
}
