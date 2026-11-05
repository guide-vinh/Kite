import AppKit
import TerminalCore

/// Maps an AppKit key event to TerminalCore's platform-neutral `KeyEvent` (ADR 0031 D7). Pure: reads only the event
/// (and, for a text key's base character, the current keyboard layout through `characters(byApplyingModifiers:)`).
enum TerminalKeyEventMapper {
    /// The key event, or nil when the event has no characters and no known key (nothing to send).
    static func keyEvent(from event: NSEvent) -> KeyEvent? {
        let modifiers = modifiers(from: event.modifierFlags)
        if let key = TerminalKeyCodeTable.key(for: event) {
            // Shift-Tab may arrive as `.backTab` without the Shift flag (synthetic events): it is Tab with Shift.
            let backTab: KeyModifiers = event.specialKey == .backTab ? .shift : []
            return KeyEvent(key: key, modifiers: modifiers.union(backTab))
        }
        guard let base = baseCharacter(of: event), !isFunctionKeyCharacter(base) else {
            return nil
        }
        return KeyEvent(key: .character(base), modifiers: modifiers, text: event.characters)
    }

    /// Shift, Control, Command, and the Option side(s) from the device-dependent bits (Q3); Option without a side bit
    /// (synthesised events) counts as left Option [design choice, Lead].
    static func modifiers(from flags: NSEvent.ModifierFlags) -> KeyModifiers {
        var modifiers: KeyModifiers = []
        if flags.contains(.shift) {
            modifiers.insert(.shift)
        }
        if flags.contains(.control) {
            modifiers.insert(.control)
        }
        if flags.contains(.command) {
            modifiers.insert(.command)
        }
        if flags.contains(.option) {
            let left = flags.rawValue & TerminalInputConstants.leftOptionDeviceMask != 0
            let right = flags.rawValue & TerminalInputConstants.rightOptionDeviceMask != 0
            if left || !right {
                modifiers.insert(.leftOption)
            }
            if right {
                modifiers.insert(.rightOption)
            }
        }
        return modifiers
    }

    /// The character of the key with Shift applied and Option/Control not applied: from the keyboard layout when
    /// it knows the key, else `charactersIgnoringModifiers`, else `characters`.
    private static func baseCharacter(of event: NSEvent) -> Character? {
        let shiftOnly = event.modifierFlags.intersection(.shift)
        if let layout = event.characters(byApplyingModifiers: shiftOnly)?.first, !isControlCharacter(layout) {
            return layout
        }
        return event.charactersIgnoringModifiers?.first ?? event.characters?.first
    }

    private static func isControlCharacter(_ character: Character) -> Bool {
        character.unicodeScalars.allSatisfy { $0.properties.generalCategory == .control }
    }

    private static func isFunctionKeyCharacter(_ character: Character) -> Bool {
        character.unicodeScalars.contains { TerminalInputConstants.functionKeyCharacters.contains($0.value) }
    }
}
