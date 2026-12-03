import Foundation

/// `KeyModifiers` as AppKit's `NSEvent.ModifierFlags` raw value (Foundation only here; the values are AppKit's
/// documented device-independent flags), for the copy's command channel (`CopyHook`).
public enum HookModifierFlags {
    public static let shift: UInt = 1 << 17
    public static let control: UInt = 1 << 18
    public static let option: UInt = 1 << 19
    public static let command: UInt = 1 << 20
    public static let function: UInt = 1 << 23

    public static func raw(_ modifiers: KeyModifiers) -> UInt {
        var raw: UInt = 0
        let pairs: [(KeyModifiers, UInt)] = [
            (.shift, shift), (.control, control), (.option, option), (.command, command), (.function, function),
        ]
        for (modifier, flag) in pairs where modifiers.contains(modifier) {
            raw |= flag
        }
        return raw
    }
}
