import AppKit
@testable import TerminalKit
import Testing

/// View > Bigger (⌘+, and ⌘= without Shift), Smaller (⌘−) and Actual Size (⌘0) must reach the main menu while the
/// terminal has focus, like ⌘P (`TerminalMenuKeyEquivalentTests`): the real session view declines them in
/// `performKeyEquivalent` and writes nothing to the shell, in both keyboard modes.
@MainActor
struct TerminalZoomKeyEquivalentTests {
    private struct Key {
        let characters: String
        let modifiers: NSEvent.ModifierFlags
        let keyCode: UInt16
    }

    /// ANSI key codes: `=`/`+` 24, `-` 27, `0` 29.
    private static let keys = [
        Key(characters: "+", modifiers: [.command, .shift], keyCode: 24),
        Key(characters: "=", modifiers: .command, keyCode: 24),
        Key(characters: "-", modifiers: .command, keyCode: 27),
        Key(characters: "0", modifiers: .command, keyCode: 29),
    ]

    @Test(arguments: [TerminalKeyboardMode.legacy, .kittyThirtyOne])
    func terminalViewDeclinesZoomKeyEquivalents(mode: TerminalKeyboardMode) throws {
        let harness = try TerminalInputHarness(mode: mode)
        let sentBefore = harness.bytes
        for key in Self.keys {
            let event = try #require(NSEvent.keyEvent(
                with: .keyDown,
                location: .zero,
                modifierFlags: key.modifiers,
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: harness.window.windowNumber,
                context: nil,
                characters: key.characters,
                charactersIgnoringModifiers: key.characters,
                isARepeat: false,
                keyCode: key.keyCode
            ))
            #expect(harness.view.performKeyEquivalent(with: event) == false, "\(key.characters)")
            #expect(harness.window.contentView?.performKeyEquivalent(with: event) == false, "\(key.characters)")
        }
        #expect(harness.bytes == sentBefore)
    }
}
