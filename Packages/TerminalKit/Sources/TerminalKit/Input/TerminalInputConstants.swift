import Foundation

/// Named bits and ranges of keyboard input (CLAUDE.md §4: no inline numbers; ADR 0031 D7).
enum TerminalInputConstants {
    /// `NX_DEVICELALTKEYMASK`: the device-dependent bit of `NSEvent.ModifierFlags.rawValue` set while the LEFT
    /// Option key is held (IOKit `IOLLEvent.h`).
    static let leftOptionDeviceMask: UInt = 0x20
    /// `NX_DEVICERALTKEYMASK`: the same bit for the RIGHT Option key.
    static let rightOptionDeviceMask: UInt = 0x40
    /// The private-use block AppKit uses for function-key characters (`NSUpArrowFunctionKey` U+F700 …
    /// `NSModeSwitchFunctionKey` and the rest of Apple's reserved range). Such a character is never sent as text.
    static let functionKeyCharacters: ClosedRange<UInt32> = 0xF700 ... 0xF8FF
    /// ESC as a character, for an Escape event recognised by its characters (synthetic events without a key code).
    static let escapeCharacter: Character = "\u{1B}"
}
