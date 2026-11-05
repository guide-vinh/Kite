import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// `TerminalKeyEventMapper` (TE-IN-01/04/06): AppKit key events, written with literal US-layout characters and ANSI
/// virtual key codes, map to the expected `KeyEvent`.
@MainActor
struct TerminalKeyEventMapperTests {
    private typealias Row = (label: String, chars: String, code: UInt16, flags: NSEvent.ModifierFlags, key: KeyCode)

    private static let arrowFlags: NSEvent.ModifierFlags = [.numericPad, .function]
    private static let leftOption = NSEvent.ModifierFlags(rawValue: NSEvent.ModifierFlags.option.rawValue | 0x20)
    private static let rightOption = NSEvent.ModifierFlags(rawValue: NSEvent.ModifierFlags.option.rawValue | 0x40)

    private static let specialRows: [Row] = [
        ("up", "\u{F700}", 126, arrowFlags, .up), ("down", "\u{F701}", 125, arrowFlags, .down),
        ("left", "\u{F702}", 123, arrowFlags, .left), ("right", "\u{F703}", 124, arrowFlags, .right),
        ("home", "\u{F729}", 115, .function, .home), ("end", "\u{F72B}", 119, .function, .end),
        ("pageUp", "\u{F72C}", 116, .function, .pageUp), ("pageDown", "\u{F72D}", 121, .function, .pageDown),
        ("help", "\u{F746}", 114, .function, .insert), ("forwardDelete", "\u{F728}", 117, .function, .forwardDelete),
        ("escape", "\u{1B}", 53, [], .escape), ("return", "\r", 36, [], .enter),
        ("tab", "\t", 48, [], .tab), ("delete", "\u{7F}", 51, [], .backspace),
        ("keypadEnter", "\u{3}", 76, .numericPad, .keypad(.enter)),
    ]

    /// F1…F20: ANSI key codes and AppKit's function-key characters U+F704…U+F717.
    private static let functionRows: [Row] = [
        ("F1", "\u{F704}", 122, .function, .function(1)), ("F2", "\u{F705}", 120, .function, .function(2)),
        ("F3", "\u{F706}", 99, .function, .function(3)), ("F4", "\u{F707}", 118, .function, .function(4)),
        ("F5", "\u{F708}", 96, .function, .function(5)), ("F6", "\u{F709}", 97, .function, .function(6)),
        ("F7", "\u{F70A}", 98, .function, .function(7)), ("F8", "\u{F70B}", 100, .function, .function(8)),
        ("F9", "\u{F70C}", 101, .function, .function(9)), ("F10", "\u{F70D}", 109, .function, .function(10)),
        ("F11", "\u{F70E}", 103, .function, .function(11)), ("F12", "\u{F70F}", 111, .function, .function(12)),
        ("F13", "\u{F710}", 105, .function, .function(13)), ("F14", "\u{F711}", 107, .function, .function(14)),
        ("F15", "\u{F712}", 113, .function, .function(15)), ("F16", "\u{F713}", 106, .function, .function(16)),
        ("F17", "\u{F714}", 64, .function, .function(17)), ("F18", "\u{F715}", 79, .function, .function(18)),
        ("F19", "\u{F716}", 80, .function, .function(19)), ("F20", "\u{F717}", 90, .function, .function(20)),
    ]

    private static let keypadRows: [Row] = [
        ("kp0", "0", 82, .numericPad, .keypad(.digit0)), ("kp1", "1", 83, .numericPad, .keypad(.digit1)),
        ("kp2", "2", 84, .numericPad, .keypad(.digit2)), ("kp3", "3", 85, .numericPad, .keypad(.digit3)),
        ("kp4", "4", 86, .numericPad, .keypad(.digit4)), ("kp5", "5", 87, .numericPad, .keypad(.digit5)),
        ("kp6", "6", 88, .numericPad, .keypad(.digit6)), ("kp7", "7", 89, .numericPad, .keypad(.digit7)),
        ("kp8", "8", 91, .numericPad, .keypad(.digit8)), ("kp9", "9", 92, .numericPad, .keypad(.digit9)),
        ("kp.", ".", 65, .numericPad, .keypad(.decimal)), ("kp+", "+", 69, .numericPad, .keypad(.plus)),
        ("kp-", "-", 78, .numericPad, .keypad(.minus)), ("kp*", "*", 67, .numericPad, .keypad(.multiply)),
        ("kp/", "/", 75, .numericPad, .keypad(.divide)), ("kp=", "=", 81, .numericPad, .keypad(.equals)),
    ]

    private static func event(
        _ chars: String, ignoring: String? = nil, code: UInt16, flags: NSEvent.ModifierFlags
    ) throws -> NSEvent {
        try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: flags,
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: 0, context: nil,
            characters: chars, charactersIgnoringModifiers: ignoring ?? chars, isARepeat: false, keyCode: code
        ))
    }

    @Test func specialFunctionAndKeypadKeysMapToTheirKeyCode() throws {
        let rows = Self.specialRows + Self.functionRows + Self.keypadRows
        #expect(rows.count == 15 + 20 + 16)
        for row in rows {
            let mapped = try TerminalKeyEventMapper.keyEvent(from: Self.event(
                row.chars,
                code: row.code,
                flags: row.flags
            ))
            #expect(mapped == KeyEvent(key: row.key), "\(row.label)")
        }
    }

    @Test func shiftTabIsTabWithShift() throws {
        let mapped = try TerminalKeyEventMapper.keyEvent(from: Self.event("\u{19}", code: 48, flags: .shift))
        #expect(mapped == KeyEvent(key: .tab, modifiers: .shift))
    }

    @Test func textKeyWithShiftKeepsTheShiftedBase() throws {
        let mapped = try TerminalKeyEventMapper.keyEvent(from: Self.event("A", code: 0, flags: .shift))
        #expect(mapped == KeyEvent(key: .character("A"), modifiers: .shift, text: "A"))
    }

    @Test func controlTextKeyTakesItsBaseFromTheLayout() throws {
        let event = try Self.event("\u{3}", ignoring: "c", code: 8, flags: .control)
        #expect(TerminalKeyEventMapper.keyEvent(from: event) == KeyEvent(
            key: .character("c"), modifiers: .control, text: "\u{3}"
        ))
    }

    @Test func leftOptionKeepsTheBaseAndTheComposedText() throws {
        let event = try Self.event("ƒ", ignoring: "f", code: 3, flags: Self.leftOption)
        #expect(TerminalKeyEventMapper.keyEvent(from: event) == KeyEvent(
            key: .character("f"), modifiers: .leftOption, text: "ƒ"
        ))
    }

    @Test func rightOptionSideBitIsRightOption() throws {
        let event = try Self.event("ƒ", ignoring: "f", code: 3, flags: Self.rightOption)
        #expect(TerminalKeyEventMapper.keyEvent(from: event)?.modifiers == .rightOption)
    }

    @Test func optionWithoutASideBitIsLeftOption() throws {
        let event = try Self.event("ƒ", ignoring: "f", code: 3, flags: .option)
        #expect(TerminalKeyEventMapper.keyEvent(from: event)?.modifiers == .leftOption)
    }

    @Test func commandIsKept() throws {
        let event = try Self.event("p", code: 35, flags: .command)
        #expect(TerminalKeyEventMapper.keyEvent(from: event) == KeyEvent(
            key: .character("p"), modifiers: .command, text: "p"
        ))
    }

    @Test func eventWithoutCharactersAndUnknownKeyIsNil() throws {
        // 0x7F: no virtual key; with no characters there is nothing to send.
        let event = try Self.event("", code: 0x7F, flags: [])
        #expect(TerminalKeyEventMapper.keyEvent(from: event) == nil)
    }

    @Test func unknownFunctionKeyCharacterIsNotSentAsText() throws {
        // U+F739 (Clear on the keypad without `.numericPad` handling) is AppKit's private function-key character.
        let event = try Self.event("\u{F739}", code: 0x7F, flags: .function)
        #expect(TerminalKeyEventMapper.keyEvent(from: event) == nil)
    }
}
