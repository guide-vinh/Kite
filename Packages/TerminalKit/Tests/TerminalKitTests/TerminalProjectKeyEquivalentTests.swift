import AppKit
@testable import TerminalKit
import Testing

/// Window > Go to Project 1…9 (⌥⌘1…⌥⌘9, the project rail) must reach the main menu while the terminal has focus, like
/// ⌘P (`TerminalMenuKeyEquivalentTests`): the real session view declines them in `performKeyEquivalent` and writes
/// nothing to the shell, in both keyboard modes, whether the event carries the digit or the Option layer's character.
@MainActor
struct TerminalProjectKeyEquivalentTests {
    private struct Key {
        let digit: String
        let optionCharacter: String
        let keyCode: UInt16
    }

    /// ANSI key codes of 1…9 and the US layout's Option characters for them.
    private static let keys = [
        Key(digit: "1", optionCharacter: "¡", keyCode: 18),
        Key(digit: "2", optionCharacter: "™", keyCode: 19),
        Key(digit: "3", optionCharacter: "£", keyCode: 20),
        Key(digit: "4", optionCharacter: "¢", keyCode: 21),
        Key(digit: "5", optionCharacter: "∞", keyCode: 23),
        Key(digit: "6", optionCharacter: "§", keyCode: 22),
        Key(digit: "7", optionCharacter: "¶", keyCode: 26),
        Key(digit: "8", optionCharacter: "•", keyCode: 28),
        Key(digit: "9", optionCharacter: "ª", keyCode: 25),
    ]

    @Test(arguments: [TerminalKeyboardMode.legacy, .kittyThirtyOne])
    func terminalViewDeclinesOptionCommandDigits(mode: TerminalKeyboardMode) throws {
        let harness = try TerminalInputHarness(mode: mode)
        let sentBefore = harness.bytes
        for key in Self.keys {
            for characters in [key.digit, key.optionCharacter] {
                let event = try #require(NSEvent.keyEvent(
                    with: .keyDown,
                    location: .zero,
                    modifierFlags: [.option, .command],
                    timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: harness.window.windowNumber,
                    context: nil,
                    characters: characters,
                    charactersIgnoringModifiers: key.digit,
                    isARepeat: false,
                    keyCode: key.keyCode
                ))
                #expect(harness.view.performKeyEquivalent(with: event) == false, "⌥⌘\(key.digit) \(characters)")
                #expect(harness.window.contentView?.performKeyEquivalent(with: event) == false, "⌥⌘\(key.digit)")
            }
        }
        #expect(harness.bytes == sentBefore)
    }

    /// Window > Switch Project… (⌃⌘P, the project quick switcher) reaches the main menu the same way.
    @Test(arguments: [TerminalKeyboardMode.legacy, .kittyThirtyOne])
    func terminalViewDeclinesControlCommandP(mode: TerminalKeyboardMode) throws {
        let harness = try TerminalInputHarness(mode: mode)
        let sentBefore = harness.bytes
        // ⌃P types U+0010; `charactersIgnoringModifiers` keeps the "p" of ANSI key code 35.
        for characters in ["\u{10}", "p"] {
            let event = try #require(NSEvent.keyEvent(
                with: .keyDown,
                location: .zero,
                modifierFlags: [.control, .command],
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: harness.window.windowNumber,
                context: nil,
                characters: characters,
                charactersIgnoringModifiers: "p",
                isARepeat: false,
                keyCode: 35
            ))
            #expect(harness.view.performKeyEquivalent(with: event) == false, "⌃⌘P \(characters.debugDescription)")
            #expect(harness.window.contentView?.performKeyEquivalent(with: event) == false, "⌃⌘P")
        }
        #expect(harness.bytes == sentBefore)
    }
}
