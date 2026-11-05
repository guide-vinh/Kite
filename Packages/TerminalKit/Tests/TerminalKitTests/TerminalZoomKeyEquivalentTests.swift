import AppKit
@testable import TerminalKit
import Testing

/// View > Bigger (Kite classic ⌘+, and ⌘= without Shift; JetBrains ⌃⇧=), Smaller (⌘− / ⌃⇧-) and Actual Size
/// (⌘0 / ⌃⇧0) must reach the main menu while the
/// terminal has focus, like ⌘P (`TerminalMenuKeyEquivalentTests`): the real session view declines them in
/// `performKeyEquivalent` and writes nothing to the shell, in both keyboard modes.
@MainActor
struct TerminalZoomKeyEquivalentTests {
    private struct Key {
        let characters: String
        let modifiers: NSEvent.ModifierFlags
        let keyCode: UInt16
        /// As a US layout reports it with these modifiers (Shift changes it); `characters` when `nil`.
        var ignoringModifiers: String?
    }

    /// ANSI key codes: `=`/`+` 24, `-` 27, `0` 29. Kite classic ⌘+ / ⌘= / ⌘- / ⌘0, JetBrains ⌃⇧= / ⌃⇧- / ⌃⇧0
    /// (characters as `NSEvent(cgEvent:)` reports them on a US layout: ⌃⇧- types U+001F).
    private static let keys = [
        Key(characters: "+", modifiers: [.command, .shift], keyCode: 24),
        Key(characters: "=", modifiers: .command, keyCode: 24),
        Key(characters: "-", modifiers: .command, keyCode: 27),
        Key(characters: "0", modifiers: .command, keyCode: 29),
        Key(characters: "=", modifiers: [.control, .shift], keyCode: 24, ignoringModifiers: "+"),
        Key(characters: "\u{1F}", modifiers: [.control, .shift], keyCode: 27, ignoringModifiers: "_"),
        Key(characters: "0", modifiers: [.control, .shift], keyCode: 29, ignoringModifiers: ")"),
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
                charactersIgnoringModifiers: key.ignoringModifiers ?? key.characters,
                isARepeat: false,
                keyCode: key.keyCode
            ))
            #expect(harness.view.performKeyEquivalent(with: event) == false, "\(key.characters)")
            #expect(harness.window.contentView?.performKeyEquivalent(with: event) == false, "\(key.characters)")
        }
        #expect(harness.bytes == sentBefore)
    }
}
