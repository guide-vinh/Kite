import AppKit
@testable import TerminalKit
import Testing

/// Port of `TerminalProjectKeyEquivalentTests` to the own view: Window > Go to Project 1…9 (⌥⌘1…⌥⌘9) is declined in
/// `performKeyEquivalent` whether the event carries the digit or the US Option layer's character, and sends nothing.
@MainActor
struct GridProjectKeyEquivalentTests {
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
    func gridViewDeclinesOptionCommandDigits(mode: TerminalKeyboardMode) throws {
        let harness = try GridInputHarness.make(mode)
        for key in Self.keys {
            for characters in [key.digit, key.optionCharacter] {
                let event = try harness.appKitEvent(
                    characters, ignoring: key.digit, keyCode: key.keyCode, modifiers: [.option, .command]
                )
                #expect(harness.view.performKeyEquivalent(with: event) == false, "⌥⌘\(key.digit) \(characters)")
                #expect(harness.window.contentView?.performKeyEquivalent(with: event) == false, "⌥⌘\(key.digit)")
                harness.view.keyDown(with: event)
            }
        }
        #expect(harness.bytes.isEmpty)
    }
}
