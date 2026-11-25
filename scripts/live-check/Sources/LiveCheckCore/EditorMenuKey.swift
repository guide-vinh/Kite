import Foundation

/// The key stroke that triggers a menu item, from its Accessibility attributes `AXMenuItemCmdChar` and
/// `AXMenuItemCmdModifiers` (bits as in `MenuShortcut`), so a check presses whatever key the current keymap gives
/// (JetBrains or Kite classic) instead of assuming one. `nil` when the item has no key or the key has no `KeyCode`.
public enum EditorMenuKey {
    static let punctuation: [Character: KeyCode] = [
        "-": .minus, "=": .equal, "[": .leftBracket, "]": .rightBracket, ",": .comma, ".": .period, "/": .slash,
        ";": .semicolon, "'": .quote, "\\": .backslash, "`": .grave, " ": .space,
        "0": .zero, "1": .one, "2": .two, "3": .three, "4": .four, "5": .five, "6": .six, "7": .seven, "8": .eight,
        "9": .nine,
    ]

    /// Unprintable key characters AppKit reports (control characters, `NSUpArrowFunctionKey`…).
    static let special: [UInt32: KeyCode] = [
        0x08: .delete, 0x7F: .delete, 0x09: .tab, 0x0D: .returnKey, 0x03: .returnKey, 0x1B: .escape,
        0xF700: .upArrow, 0xF701: .downArrow, 0xF702: .leftArrow, 0xF703: .rightArrow, 0xF728: .forwardDelete,
        0xF729: .home, 0xF72B: .end, 0xF72C: .pageUp, 0xF72D: .pageDown,
    ]

    public static func stroke(character: String?, modifiers: Int?) -> KeyStroke? {
        guard let character, character.unicodeScalars.count == 1, let scalar = character.unicodeScalars.first,
              let key = key(for: scalar)
        else { return nil }
        return KeyStroke(key, keyModifiers(modifiers ?? 0))
    }

    static func key(for scalar: Unicode.Scalar) -> KeyCode? {
        if let special = special[scalar.value] {
            return special
        }
        let character = Character(String(scalar).lowercased())
        if let mark = punctuation[character] {
            return mark
        }
        return KeyCode.allCases.first { String(character) == "\($0)" }
    }

    static func keyModifiers(_ flags: Int) -> KeyModifiers {
        var modifiers: KeyModifiers = []
        if flags & MenuShortcut.shiftBit != 0 {
            modifiers.insert(.shift)
        }
        if flags & MenuShortcut.optionBit != 0 {
            modifiers.insert(.option)
        }
        if flags & MenuShortcut.controlBit != 0 {
            modifiers.insert(.control)
        }
        if flags & MenuShortcut.noCommandBit == 0 {
            modifiers.insert(.command)
        }
        return modifiers
    }
}
