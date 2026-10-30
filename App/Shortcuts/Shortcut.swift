import AppKit
import SwiftUI

/// A key combination: one key character plus a set of modifier keys.
struct Shortcut: Hashable, Sendable {
    let key: Character
    let modifiers: Set<ShortcutModifier>

    /// The SwiftUI shortcut for `.keyboardShortcut(_:)`.
    var keyboardShortcut: KeyboardShortcut {
        let eventModifiers = modifiers.reduce(into: EventModifiers()) { result, modifier in
            result.insert(modifier.eventModifiers)
        }
        return KeyboardShortcut(KeyEquivalent(key), modifiers: eventModifiers)
    }

    /// The key and modifiers for a SwiftUI `onKeyPress` handler.
    var keyEquivalent: KeyEquivalent {
        KeyEquivalent(key)
    }

    var eventModifiers: EventModifiers {
        keyboardShortcut.modifiers
    }

    /// The modifiers as AppKit flags.
    var modifierFlags: NSEvent.ModifierFlags {
        modifiers.reduce(into: NSEvent.ModifierFlags()) { result, modifier in
            result.insert(modifier.modifierFlag)
        }
    }

    /// The shortcut as menus show it, e.g. "⌘O", "⇧⌘T" or "⌘⌫" (modifier glyphs in the system order ⌃⌥⇧⌘, then the
    /// key: ↩ for Return, ⌫ for Delete, otherwise the character in upper case). Used where `.keyboardShortcut` draws
    /// no hint (the Welcome screen, tooltips).
    func displayText(bundle: Bundle = .main, locale: Locale = .current) -> String {
        let glyphs = ShortcutModifier.displayOrder
            .filter(modifiers.contains)
            .map { $0.glyph(bundle: bundle, locale: locale) }
        return glyphs.joined() + keyText(bundle: bundle, locale: locale)
    }

    private func keyText(bundle: Bundle, locale: Locale) -> String {
        switch key {
        case KeyEquivalent.return.character:
            String(localized: "shortcut.key.return", bundle: bundle, locale: locale)
        case KeyEquivalent.delete.character:
            String(localized: "shortcut.key.delete", bundle: bundle, locale: locale)
        default:
            String(key).uppercased(with: locale)
        }
    }
}
