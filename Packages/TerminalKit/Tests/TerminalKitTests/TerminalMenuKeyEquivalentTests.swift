import AppKit
@testable import TerminalKit
import Testing

/// Kite's menu key equivalents (⌘P Open Quickly, ⇧⌘F Find in Files) must reach the main menu while the terminal has
/// focus: AppKit offers a ⌘ key-down to the key window's views (`performKeyEquivalent`) and the main menu before the
/// first responder's `keyDown`. Neither SwiftTerm (v1.19.0 `MacTerminalView`) nor `KiteTerminalView` overrides
/// `performKeyEquivalent`, so the real session view declines them and writes nothing to the shell.
@MainActor
struct TerminalMenuKeyEquivalentTests {
    private static let commandP = (characters: "p", modifiers: NSEvent.ModifierFlags.command, keyCode: UInt16(35))
    private static let shiftCommandF = (
        characters: "f",
        modifiers: NSEvent.ModifierFlags([.command, .shift]),
        keyCode: UInt16(3)
    )

    @Test(arguments: [TerminalKeyboardMode.legacy, .kittyThirtyOne])
    func terminalViewDeclinesMenuKeyEquivalents(mode: TerminalKeyboardMode) throws {
        let harness = try TerminalInputHarness(mode: mode)
        let sentBefore = harness.bytes
        for key in [Self.commandP, Self.shiftCommandF] {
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
            #expect(harness.view.performKeyEquivalent(with: event) == false)
            #expect(harness.window.contentView?.performKeyEquivalent(with: event) == false)
        }
        #expect(harness.bytes == sentBefore)
    }
}
