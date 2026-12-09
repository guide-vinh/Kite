import AppKit
@testable import TerminalKit
import Testing

/// TE-IN-05 for the own view (port of `TerminalMenuKeyEquivalentTests`): every menu key of both keymap presets
/// (step 25 at `d7b0391`), their reserved system keys and Settings reach the main menu while the terminal has focus.
/// The view and the window's content view decline each in `performKeyEquivalent`, and `keyDown` of every ⌘ key sends
/// nothing. Events carry US-layout characters and ANSI virtual key codes.
@MainActor
struct GridMenuKeyEquivalentTests {
    private struct Key {
        let label: String
        let characters: String
        let ignoring: String
        let modifiers: NSEvent.ModifierFlags
        let keyCode: UInt16

        init(
            _ label: String,
            _ characters: String,
            _ modifiers: NSEvent.ModifierFlags,
            _ keyCode: UInt16,
            ignoring: String? = nil
        ) {
            self.label = label
            self.characters = characters
            self.ignoring = ignoring ?? characters
            self.modifiers = modifiers
            self.keyCode = keyCode
        }
    }

    private static let cmd = NSEvent.ModifierFlags.command
    private static let shiftCmd: NSEvent.ModifierFlags = [.shift, .command]
    private static let optCmd: NSEvent.ModifierFlags = [.option, .command]
    private static let arrow: NSEvent.ModifierFlags = [.option, .shift, .numericPad, .function]

    private static let commandKeys: [Key] = [
        Key("⌘O", "o", cmd, 31), Key("⌘T", "t", cmd, 17), Key("⌘W", "w", cmd, 13), Key("⌘⌫", "\u{7F}", cmd, 51),
        Key("⌘S", "s", cmd, 1), Key("⌘F", "f", cmd, 3), Key("⌘R", "r", cmd, 15),
        Key("⌥⌘F", "ƒ", optCmd, 3, ignoring: "f"), Key("⌘G", "g", cmd, 5), Key("⇧⌘G", "G", shiftCmd, 5),
        Key("⌘E", "e", cmd, 14), Key("⌘L", "l", cmd, 37), Key("⇧⌘]", "}", shiftCmd, 30), Key("⇧⌘[", "{", shiftCmd, 33),
        Key("⇧⌘O", "O", shiftCmd, 31), Key("⌘P", "p", cmd, 35), Key("⇧⌘F", "F", shiftCmd, 3),
        Key("⇧⌘A", "A", shiftCmd, 0), Key("⇧⌘P", "P", shiftCmd, 35), Key("⌘1", "1", cmd, 18), Key("⌘2", "2", cmd, 19),
        Key("⌘3", "3", cmd, 20), Key("⌘9", "9", cmd, 25), Key("⌘0", "0", cmd, 29), Key("⌘+", "+", shiftCmd, 24),
        Key("⌘=", "=", cmd, 24), Key("⌘-", "-", cmd, 27), Key("⌘/", "/", cmd, 44), Key("⌘D", "d", cmd, 2),
        Key("⌥⌘[", "“", optCmd, 33, ignoring: "["), Key("⌥⌘]", "‘", optCmd, 30, ignoring: "]"),
        Key("⌘,", ",", cmd, 43), Key("⌘Q", "q", cmd, 12), Key("⌘H", "h", cmd, 4),
        Key("⌥⌘H", "˙", optCmd, 4, ignoring: "h"), Key("⌘M", "m", cmd, 46), Key("⌘C", "c", cmd, 8),
        Key("⌘V", "v", cmd, 9), Key("⌘X", "x", cmd, 7), Key("⌘Z", "z", cmd, 6), Key("⇧⌘Z", "Z", shiftCmd, 6),
        Key("⌘A", "a", cmd, 0), Key("⌘N", "n", cmd, 45), Key("⌘`", "`", cmd, 50), Key("⇧⌘`", "~", shiftCmd, 50),
        Key("⌘Tab", "\t", cmd, 48), Key("⇧⌘Tab", "\u{19}", shiftCmd, 48),
    ]

    /// ⌥⌘1…⌥⌘9 (Window > Go to Project), each with the digit and with the US Option layer's character.
    private static let projectKeys: [Key] = [
        ("1", "¡", 18), ("2", "™", 19), ("3", "£", 20), ("4", "¢", 21), ("5", "∞", 23),
        ("6", "§", 22), ("7", "¶", 26), ("8", "•", 28), ("9", "ª", 25),
    ].flatMap { digit, option, code in
        [
            Key("⌥⌘\(digit)", digit, optCmd, code, ignoring: digit),
            Key("⌥⌘\(digit) \(option)", option, optCmd, code, ignoring: digit),
        ]
    }

    /// Menu keys without ⌘: only the `performKeyEquivalent` half applies (they are terminal keys otherwise).
    private static let otherKeys: [Key] = [
        Key("⌃Tab", "\t", .control, 48), Key("⌃⇧Tab", "\u{19}", [.control, .shift], 48),
        Key("⌥F12", "\u{F70F}", [.option, .function], 111), Key("⌃`", "`", .control, 50),
        Key("⌃⇧=", "+", [.control, .shift], 24), Key("⌃⇧-", "_", [.control, .shift], 27),
        Key("⌃⇧0", ")", [.control, .shift], 29), Key("⌥⇧↑", "\u{F700}", arrow, 126),
        Key("⌥⇧↓", "\u{F701}", arrow, 125), Key("⇧F6", "\u{F709}", [.shift, .function], 97),
    ]

    private static func event(_ key: Key, window: NSWindow) throws -> NSEvent {
        try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: key.modifiers,
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
            characters: key.characters, charactersIgnoringModifiers: key.ignoring, isARepeat: false,
            keyCode: key.keyCode
        ))
    }

    @Test func listsEveryKey() {
        #expect(Self.commandKeys.count == 47)
        #expect(Self.projectKeys.count == 18)
        #expect(Self.otherKeys.count == 10)
    }

    @Test(arguments: [TerminalKeyboardMode.legacy, .kittyThirtyOne])
    func viewDeclinesEveryCommandKeyAndKeyDownSendsNothing(mode: TerminalKeyboardMode) throws {
        let harness = try GridInputHarness.make(mode)
        for key in Self.commandKeys + Self.projectKeys {
            let event = try Self.event(key, window: harness.window)
            #expect(harness.view.performKeyEquivalent(with: event) == false, "\(key.label)")
            #expect(harness.window.contentView?.performKeyEquivalent(with: event) == false, "\(key.label)")
            harness.view.keyDown(with: event)
            // ⌘⌫ is also the Mac's delete-to-line-start: when no menu takes it, the view sends ⌃U (FIXBASICS).
            #expect(harness.bytes == (key.label == "⌘⌫" ? [0x15] : []), "\(key.label)")
            harness.clearBytes()
        }
    }

    /// FIXBASICS (BASICS2 bug 4): ⌘← and ⌘→, which no menu takes, go to the line's start and end, as in Terminal.app.
    @Test func commandArrowsSendTheLineStartAndEnd() throws {
        let harness = try GridInputHarness.make(.legacy)
        let arrows: NSEvent.ModifierFlags = [.command, .numericPad, .function]
        let left = try Self.event(Key("⌘←", "\u{F702}", arrows, 123), window: harness.window)
        let right = try Self.event(Key("⌘→", "\u{F703}", arrows, 124), window: harness.window)
        #expect(harness.view.performKeyEquivalent(with: left) == false)
        harness.view.keyDown(with: left)
        harness.view.keyDown(with: right)
        #expect(harness.bytes == [0x01, 0x05])
    }

    @Test(arguments: [TerminalKeyboardMode.legacy, .kittyThirtyOne])
    func viewDeclinesMenuKeysWithoutCommand(mode: TerminalKeyboardMode) throws {
        let harness = try GridInputHarness.make(mode)
        for key in Self.otherKeys {
            let event = try Self.event(key, window: harness.window)
            #expect(harness.view.performKeyEquivalent(with: event) == false, "\(key.label)")
            #expect(harness.window.contentView?.performKeyEquivalent(with: event) == false, "\(key.label)")
        }
        #expect(harness.bytes.isEmpty)
    }
}
