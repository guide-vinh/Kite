import AppKit
import Carbon.HIToolbox
import TerminalCore

/// Which `KeyCode` a non-text key is, from its virtual key code (`kVK_*`, layout independent) or, for events without
/// a meaningful key code, from AppKit's `specialKey` (ADR 0031 D7, TE-IN-04).
enum TerminalKeyCodeTable {
    /// Non-text keys by virtual key code.
    static let specialKeys: [Int: KeyCode] = [
        kVK_UpArrow: .up, kVK_DownArrow: .down, kVK_LeftArrow: .left, kVK_RightArrow: .right,
        kVK_Home: .home, kVK_End: .end, kVK_PageUp: .pageUp, kVK_PageDown: .pageDown,
        // The Mac "Help" key sits where PC keyboards have Insert.
        kVK_Help: .insert, kVK_ForwardDelete: .forwardDelete,
        kVK_Escape: .escape, kVK_Return: .enter, kVK_Tab: .tab, kVK_Delete: .backspace,
        kVK_F1: .function(1), kVK_F2: .function(2), kVK_F3: .function(3), kVK_F4: .function(4),
        kVK_F5: .function(5), kVK_F6: .function(6), kVK_F7: .function(7), kVK_F8: .function(8),
        kVK_F9: .function(9), kVK_F10: .function(10), kVK_F11: .function(11), kVK_F12: .function(12),
        kVK_F13: .function(13), kVK_F14: .function(14), kVK_F15: .function(15), kVK_F16: .function(16),
        kVK_F17: .function(17), kVK_F18: .function(18), kVK_F19: .function(19), kVK_F20: .function(20),
    ]

    /// Keypad keys by virtual key code; used only when the event carries `.numericPad`.
    static let keypadKeys: [Int: KeypadKey] = [
        kVK_ANSI_Keypad0: .digit0, kVK_ANSI_Keypad1: .digit1, kVK_ANSI_Keypad2: .digit2,
        kVK_ANSI_Keypad3: .digit3, kVK_ANSI_Keypad4: .digit4, kVK_ANSI_Keypad5: .digit5,
        kVK_ANSI_Keypad6: .digit6, kVK_ANSI_Keypad7: .digit7, kVK_ANSI_Keypad8: .digit8,
        kVK_ANSI_Keypad9: .digit9, kVK_ANSI_KeypadDecimal: .decimal, kVK_ANSI_KeypadEnter: .enter,
        kVK_ANSI_KeypadPlus: .plus, kVK_ANSI_KeypadMinus: .minus, kVK_ANSI_KeypadMultiply: .multiply,
        kVK_ANSI_KeypadDivide: .divide, kVK_ANSI_KeypadEquals: .equals,
    ]

    /// Non-text keys by AppKit's `specialKey` (derived from the event's characters). Computed, not stored:
    /// `NSEvent.SpecialKey` is not `Sendable`, so a stored static table is not allowed.
    static var specialKeysByCharacter: [NSEvent.SpecialKey: KeyCode] {
        [
            .upArrow: .up, .downArrow: .down, .leftArrow: .left, .rightArrow: .right,
            .home: .home, .end: .end, .pageUp: .pageUp, .pageDown: .pageDown,
            .help: .insert, .insert: .insert, .deleteForward: .forwardDelete,
            .delete: .backspace, .backspace: .backspace, .tab: .tab, .backTab: .tab,
            .carriageReturn: .enter, .enter: .enter, .newline: .enter,
            .f1: .function(1), .f2: .function(2), .f3: .function(3), .f4: .function(4), .f5: .function(5),
            .f6: .function(6), .f7: .function(7), .f8: .function(8), .f9: .function(9), .f10: .function(10),
            .f11: .function(11), .f12: .function(12), .f13: .function(13), .f14: .function(14),
            .f15: .function(15), .f16: .function(16), .f17: .function(17), .f18: .function(18),
            .f19: .function(19), .f20: .function(20),
        ]
    }

    /// The non-text key of `event`, or nil for a text key.
    static func key(for event: NSEvent) -> KeyCode? {
        let code = Int(event.keyCode)
        if event.modifierFlags.contains(.numericPad), let keypad = keypadKeys[code] {
            return .keypad(keypad)
        }
        if let key = specialKeys[code] {
            return key
        }
        // With Control the characters are control codes of a text key (Ctrl-C is U+0003, which AppKit also calls
        // `.enter`), so only the key code identifies a non-text key.
        guard !event.modifierFlags.contains(.control) else {
            return nil
        }
        if let special = event.specialKey, let key = specialKeysByCharacter[special] {
            return key
        }
        if event.characters?.first == TerminalInputConstants.escapeCharacter {
            return .escape
        }
        return nil
    }
}
