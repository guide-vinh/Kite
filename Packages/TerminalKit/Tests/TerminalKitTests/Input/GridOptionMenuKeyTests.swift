import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// Option-as-Meta (T10's `terminal.optionAsMeta`) only changes how `keyDown` encodes ⌥ keys; AppKit asks
/// `performKeyEquivalent` (and the main menu) first. For every setting and either Option key (the device-dependent
/// side bit set), the own view declines the keymaps' ⌥ menu keys — ⌥F12, ⌥⇧↑, ⌥⇧↓ (JetBrains), ⌥⌘[, ⌥⌘], ⌥⌘F
/// (Kite classic) and ⌥⌘1…⌥⌘9 (both) — and a ⌥⌘ key's `keyDown` sends nothing, so none of them reaches the program.
@MainActor
struct GridOptionMenuKeyTests {
    private struct Key {
        let label: String
        let characters: String
        let ignoring: String
        let modifiers: NSEvent.ModifierFlags
        let keyCode: UInt16
    }

    private static let arrow: NSEvent.ModifierFlags = [.option, .shift, .numericPad, .function]
    private static let optCmd: NSEvent.ModifierFlags = [.option, .command]

    /// US-layout characters and ANSI key codes; ⌥⌘1…9 with the Option layer's characters.
    private static let keys: [Key] = [
        Key(label: "⌥F12", characters: "\u{F70F}", ignoring: "\u{F70F}", modifiers: [.option, .function], keyCode: 111),
        Key(label: "⌥⇧↑", characters: "\u{F700}", ignoring: "\u{F700}", modifiers: arrow, keyCode: 126),
        Key(label: "⌥⇧↓", characters: "\u{F701}", ignoring: "\u{F701}", modifiers: arrow, keyCode: 125),
        Key(label: "⌥⌘[", characters: "“", ignoring: "[", modifiers: optCmd, keyCode: 33),
        Key(label: "⌥⌘]", characters: "‘", ignoring: "]", modifiers: optCmd, keyCode: 30),
        Key(label: "⌥⌘F", characters: "ƒ", ignoring: "f", modifiers: optCmd, keyCode: 3),
    ] + [
        ("1", "¡", 18), ("2", "™", 19), ("3", "£", 20), ("4", "¢", 21), ("5", "∞", 23),
        ("6", "§", 22), ("7", "¶", 26), ("8", "•", 28), ("9", "ª", 25),
    ].map { digit, option, code in
        Key(label: "⌥⌘\(digit)", characters: option, ignoring: digit, modifiers: optCmd, keyCode: code)
    }

    /// The left and right Option device bits (`TerminalInputConstants`), as a keyboard sets them, and the side each
    /// stands for.
    private static let sides: [(mask: UInt, side: KeyModifiers)] = [
        (TerminalInputConstants.leftOptionDeviceMask, .leftOption),
        (TerminalInputConstants.rightOptionDeviceMask, .rightOption),
    ]

    @Test(arguments: OptionAsMeta.allCases)
    func viewDeclinesOptionMenuKeysWithEitherOptionKey(optionAsMeta: OptionAsMeta) throws {
        let harness = try GridInputHarness()
        harness.view.optionAsMeta = optionAsMeta
        for key in Self.keys {
            for side in Self.sides {
                let flags = NSEvent.ModifierFlags(rawValue: key.modifiers.rawValue | side.mask)
                let event = try harness.appKitEvent(
                    key.characters, ignoring: key.ignoring, keyCode: key.keyCode, modifiers: flags
                )
                let modifiers = TerminalKeyEventMapper.modifiers(from: event.modifierFlags)
                #expect(modifiers.intersection(.anyOption) == side.side, "\(key.label): the side reaches the mapper")
                #expect(harness.view.performKeyEquivalent(with: event) == false, "\(key.label) \(side.side)")
                #expect(harness.window.contentView?.performKeyEquivalent(with: event) == false, "\(key.label)")
                if key.modifiers.contains(.command) {
                    harness.view.keyDown(with: event)
                }
            }
        }
        #expect(harness.bytes.isEmpty, "\(optionAsMeta): \(harness.bytes)")
    }
}
