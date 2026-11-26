import Foundation

/// A menu item's shortcut as text (`⇧⌘T`), from its Accessibility attributes `AXMenuItemCmdChar`,
/// `AXMenuItemCmdModifiers` (bit 0 shift, bit 1 option, bit 2 control, bit 3 "no command") and `AXMenuItemCmdGlyph`.
public enum MenuShortcut {
    static let shiftBit = 1 << 0
    static let optionBit = 1 << 1
    static let controlBit = 1 << 2
    static let noCommandBit = 1 << 3

    /// Glyph codes of keys without a character (Carbon menu glyph constants).
    static let glyphs: [Int: String] = [
        0x02: "⇥", 0x09: "Space", 0x0B: "↩", 0x17: "⌫", 0x1B: "⎋", 0x64: "←", 0x65: "→", 0x68: "↑", 0x6A: "↓",
    ]

    /// Unprintable key characters AppKit reports (control characters, `NSUpArrowFunctionKey`…).
    static let specialCharacters: [UInt32: String] = [
        0x08: "⌫", 0x09: "⇥", 0x0D: "↩", 0x1B: "⎋", 0x7F: "⌫",
        0xF700: "↑", 0xF701: "↓", 0xF702: "←", 0xF703: "→", 0xF728: "⌦", 0xF729: "↖", 0xF72B: "↘",
        0xF72C: "⇞", 0xF72D: "⇟",
    ]

    /// `nil` when the item has no shortcut.
    public static func text(character: String?, modifiers: Int?, glyph: Int?) -> String? {
        guard let key = key(character: character, glyph: glyph) else { return nil }
        return symbols(modifiers ?? 0) + key
    }

    private static func key(character: String?, glyph: Int?) -> String? {
        if let character, !character.isEmpty {
            guard let scalar = character.unicodeScalars.first, character.unicodeScalars.count == 1,
                  scalar.value < 0x20 || scalar.value == 0x7F || (0xF700 ... 0xF8FF).contains(scalar.value)
            else { return character }
            if let special = specialCharacters[scalar.value] {
                return special
            }
            if let glyph, glyph > 0 {
                return glyphs[glyph] ?? "glyph \(glyph)"
            }
            return String(format: "U+%04X", scalar.value)
        }
        if let glyph, glyph > 0 {
            return glyphs[glyph] ?? "glyph \(glyph)"
        }
        return nil
    }

    private static func symbols(_ flags: Int) -> String {
        var symbols = ""
        if flags & controlBit != 0 {
            symbols += "⌃"
        }
        if flags & optionBit != 0 {
            symbols += "⌥"
        }
        if flags & shiftBit != 0 {
            symbols += "⇧"
        }
        if flags & noCommandBit == 0 {
            symbols += "⌘"
        }
        return symbols
    }
}
