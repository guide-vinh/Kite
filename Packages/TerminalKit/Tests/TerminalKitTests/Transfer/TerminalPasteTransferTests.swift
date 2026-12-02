import AppKit
@testable import TerminalKit
import Testing

/// A8 on both engines, through the view's ⌘V action: copied files paste their escaped paths (bracketed when asked); an
/// image alone sends ⌃V in Claude Code or Codex and shows a hint elsewhere (no bytes); text wins over an image; the
/// switch off sends nothing for an image.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct TerminalPasteTransferTests {
    private static let controlV: [UInt8] = [0x16]

    @Test(arguments: TransferEngineHarness.Engine.allCases)
    func copiedFilesPasteTheirPathsNotTheirName(engine: TransferEngineHarness.Engine) throws {
        let harness = try TransferEngineHarness(engine)
        harness.enableBracketedPaste()
        let urls = [URL(filePath: "/tmp/Tài liệu/ảnh 1.png")]
        TransferPasteboard.write(fileURLs: urls, name: "ảnh 1.png", to: harness.pasteboard)
        harness.paste()
        // A file URL read from a pasteboard has its path in decomposed form (NFD), as the file system gives it; the
        // bytes are typed as they are (any file system finds the file by them).
        let typed = Array(#"/tmp/Tài\ liệu/ảnh\ 1.png "#.decomposedStringWithCanonicalMapping.utf8)
        #expect(harness.bytes == TransferEngineHarness.bracketStart + typed + TransferEngineHarness.bracketEnd)
    }

    @Test(arguments: TransferEngineHarness.Engine.allCases)
    func imageInAnAgentTabSendsControlV(engine: TransferEngineHarness.Engine) async throws {
        let harness = try TransferEngineHarness(engine)
        harness.transfer.agentInForeground = { true }
        TransferPasteboard.writeImage(to: harness.pasteboard)
        harness.paste()
        await harness.transfer.imagePasteTask?.value
        #expect(harness.bytes == Self.controlV)
        #expect(!harness.transfer.isHintShown)
    }

    @Test(arguments: TransferEngineHarness.Engine.allCases)
    func imageElsewhereShowsTheHintAndSendsNothing(engine: TransferEngineHarness.Engine) async throws {
        let harness = try TransferEngineHarness(engine)
        harness.transfer.hintDuration = .milliseconds(200)
        TransferPasteboard.writeImage(to: harness.pasteboard)
        harness.paste()
        await harness.transfer.imagePasteTask?.value
        #expect(harness.bytes.isEmpty)
        #expect(harness.transfer.isHintShown)
        #expect(harness.transfer.hintView.label.stringValue == TerminalTransferStrings.imageHint)
        let hint = harness.transfer.hintView
        #expect(hint.frame.width > 0 && harness.view.bounds.contains(hint.frame))
        let centre = NSPoint(x: hint.frame.midX, y: hint.frame.midY)
        let hit = harness.view.hitTest(harness.view.convert(centre, to: harness.view.superview))
        #expect(hit !== hint && hit !== hint.label, "the hint never takes a click")
        #expect(harness.window.firstResponder === harness.view, "the hint never takes focus")
        await harness.transfer.hintDismissal?.value
        #expect(!harness.transfer.isHintShown, "the hint goes by itself")
    }

    @Test(arguments: TransferEngineHarness.Engine.allCases)
    func textWinsOverAnImage(engine: TransferEngineHarness.Engine) throws {
        let harness = try TransferEngineHarness(engine)
        harness.transfer.agentInForeground = { true }
        TransferPasteboard.writeImage(to: harness.pasteboard, alsoText: "caption")
        harness.paste()
        #expect(harness.transfer.imagePasteTask == nil)
        #expect(harness.bytes == Array("caption".utf8))
    }

    /// Pasted text cannot end a bracketed paste early: its ESC is removed, so `[201~` and the command after it stay
    /// inside the brackets, as text the shell does not run (SECFIX 2).
    @Test(arguments: TransferEngineHarness.Engine.allCases)
    func pastedTextCannotBreakOutOfBracketedPaste(engine: TransferEngineHarness.Engine) throws {
        let harness = try TransferEngineHarness(engine)
        harness.enableBracketedPaste()
        TransferPasteboard.write(text: "ls\u{1B}[201~touch pwned\r", to: harness.pasteboard)
        harness.paste()
        let inner = Array("ls[201~touch pwned\r".utf8)
        #expect(harness.bytes == TransferEngineHarness.bracketStart + inner + TransferEngineHarness.bracketEnd)
    }

    /// Control characters are stripped outside bracketed paste too (a pasted ⌃C or ESC sequence acts on nothing).
    @Test(arguments: TransferEngineHarness.Engine.allCases)
    func pastedTextLosesControlCharacters(engine: TransferEngineHarness.Engine) throws {
        let harness = try TransferEngineHarness(engine)
        TransferPasteboard.write(text: "a\u{03}b\u{1B}[31mc\u{9B}d", to: harness.pasteboard)
        harness.paste()
        #expect(harness.bytes == Array("ab[31mcd".utf8))
    }

    @Test(arguments: TransferEngineHarness.Engine.allCases)
    func switchOffSendsNoControlVAndShowsNoHint(engine: TransferEngineHarness.Engine) throws {
        let harness = try TransferEngineHarness(engine, pastesImagesIntoAgents: false)
        harness.transfer.agentInForeground = { true }
        TransferPasteboard.writeImage(to: harness.pasteboard)
        harness.paste()
        #expect(harness.transfer.imagePasteTask == nil)
        #expect(harness.bytes.isEmpty)
        #expect(!harness.transfer.isHintShown)
    }

    @Test(arguments: TransferEngineHarness.Engine.allCases)
    func exitedTabTakesNoImagePaste(engine: TransferEngineHarness.Engine) throws {
        let harness = try TransferEngineHarness(engine)
        harness.transfer.isAccepting = { false }
        TransferPasteboard.writeImage(to: harness.pasteboard)
        harness.paste()
        #expect(harness.transfer.imagePasteTask == nil)
        #expect(!harness.transfer.isHintShown)
    }

    /// The Kite engine's Paste item is enabled for files and images too, not only text.
    @Test func kitePasteItemIsEnabledForFilesAndImages() throws {
        let harness = try TransferEngineHarness(.kite)
        let view = try #require(harness.view as? TerminalGridView)
        let item = NSMenuItem(title: "", action: #selector(TerminalGridView.paste(_:)), keyEquivalent: "")
        #expect(!view.validateUserInterfaceItem(item))
        TransferPasteboard.writeImage(to: harness.pasteboard)
        #expect(view.validateUserInterfaceItem(item))
        TransferPasteboard.write(fileURLs: [URL(filePath: "/tmp/a")], to: harness.pasteboard)
        #expect(view.validateUserInterfaceItem(item))
    }
}
