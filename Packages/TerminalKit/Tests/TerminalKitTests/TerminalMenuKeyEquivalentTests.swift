import AppKit
@testable import TerminalKit
import Testing

/// Kite's menu key equivalents must reach the main menu while the terminal has focus: AppKit offers a key-down to the
/// key window's views (`performKeyEquivalent`) and the main menu before the first responder's `keyDown`. Neither
/// SwiftTerm (v1.19.0 `MacTerminalView`) nor `KiteTerminalView` overrides `performKeyEquivalent`, so the real session
/// view declines them and writes nothing to the shell. The keys are those of both keymap presets (JetBrains (macOS)
/// and Kite classic, App `ShortcutRegistry`): Go to File, Find in Files, Find Action, Recent Files / Use Selection,
/// Go to Line, the tool windows and the editor's line actions.
@MainActor
struct TerminalMenuKeyEquivalentTests {
    private struct Key {
        let name: String
        let characters: String
        let charactersIgnoringModifiers: String
        let modifiers: NSEvent.ModifierFlags
        let keyCode: UInt16

        init(_ name: String, _ characters: String, _ modifiers: NSEvent.ModifierFlags, keyCode: UInt16) {
            self.init(name, characters, ignoringModifiers: characters, modifiers, keyCode: keyCode)
        }

        init(
            _ name: String,
            _ characters: String,
            ignoringModifiers: String,
            _ modifiers: NSEvent.ModifierFlags,
            keyCode: UInt16
        ) {
            self.name = name
            self.characters = characters
            charactersIgnoringModifiers = ignoringModifiers
            self.modifiers = modifiers
            self.keyCode = keyCode
        }
    }

    /// `NSF12FunctionKey` (U+F70F) as AppKit reports it.
    private static let functionKey12 = "\u{F70F}"

    @Test func functionKeyCharacterIsAppKits() {
        #expect(Self.functionKey12.unicodeScalars.first?.value == UInt32(NSF12FunctionKey))
    }

    /// Characters as a US layout reports them (Shift changes `charactersIgnoringModifiers`); ANSI key codes.
    private static let keys = [
        Key("⌘P", "p", .command, keyCode: 35),
        Key("⇧⌘F", "f", ignoringModifiers: "F", [.command, .shift], keyCode: 3),
        Key("⇧⌘O", "o", ignoringModifiers: "O", [.command, .shift], keyCode: 31),
        Key("⇧⌘A", "a", ignoringModifiers: "A", [.command, .shift], keyCode: 0),
        Key("⇧⌘P", "p", ignoringModifiers: "P", [.command, .shift], keyCode: 35),
        Key("⌘E", "e", .command, keyCode: 14),
        Key("⌘L", "l", .command, keyCode: 37),
        Key("⌘1", "1", .command, keyCode: 18),
        Key("⌘2", "2", .command, keyCode: 19),
        Key("⌘3", "3", .command, keyCode: 20),
        Key("⌘9", "9", .command, keyCode: 25),
        Key("⌘0", "0", .command, keyCode: 29),
        Key("⌥F12", functionKey12, [.option, .function], keyCode: 111),
        Key("⌃`", "`", .control, keyCode: 50),
        // Round A2's editor actions: Replace (⌘R / ⌥⌘F), Toggle Line Comment ⌘/, Duplicate ⌘D, Move Line Up / Down
        // (⌥⇧↑ ⌥⇧↓ / ⌥⌘[ ⌥⌘]), and ⌘⌫ (Move to Trash, and Delete Line in the editor).
        Key("⌘R", "r", .command, keyCode: 15),
        Key("⌥⌘F", "ƒ", ignoringModifiers: "f", [.option, .command], keyCode: 3),
        Key("⌘/", "/", .command, keyCode: 44),
        Key("⌘D", "d", .command, keyCode: 2),
        Key("⌥⇧↑", upArrow, [.option, .shift, .function, .numericPad], keyCode: 126),
        Key("⌥⇧↓", downArrow, [.option, .shift, .function, .numericPad], keyCode: 125),
        Key("⌥⌘[", "“", ignoringModifiers: "[", [.option, .command], keyCode: 33),
        Key("⌥⌘]", "‘", ignoringModifiers: "]", [.option, .command], keyCode: 30),
        Key("⌘⌫", delete, .command, keyCode: 51),
        // Brief 49 Peer 4: Previous / Next Prompt and Clear Terminal, menu items while a terminal has focus.
        Key("⌘↑", upArrow, [.command, .function, .numericPad], keyCode: 126),
        Key("⌘↓", downArrow, [.command, .function, .numericPad], keyCode: 125),
        Key("⌘K", "k", .command, keyCode: 40),
    ]

    /// `NSUpArrowFunctionKey` / `NSDownArrowFunctionKey` and `NSDeleteCharacter` (what the ⌫ key types).
    private static let upArrow = "\u{F700}"
    private static let downArrow = "\u{F701}"
    private static let delete = "\u{7F}"

    @Test(arguments: [TerminalKeyboardMode.legacy, .kittyThirtyOne])
    func terminalViewDeclinesMenuKeyEquivalents(mode: TerminalKeyboardMode) throws {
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
                charactersIgnoringModifiers: key.charactersIgnoringModifiers,
                isARepeat: false,
                keyCode: key.keyCode
            ))
            #expect(harness.view.performKeyEquivalent(with: event) == false, "\(key.name)")
            #expect(harness.window.contentView?.performKeyEquivalent(with: event) == false, "\(key.name)")
        }
        #expect(harness.bytes == sentBefore)
    }
}
