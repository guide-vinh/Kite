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

    /// The shortcut as menus show it, e.g. "⌘O" or "⇧⌘T" (modifier glyphs in the system order ⌃⌥⇧⌘, then the key
    /// in upper case). Used where `.keyboardShortcut` draws no hint (the Welcome screen).
    func displayText(bundle: Bundle = .main, locale: Locale = .current) -> String {
        let glyphs = ShortcutModifier.displayOrder
            .filter(modifiers.contains)
            .map { $0.glyph(bundle: bundle, locale: locale) }
        return glyphs.joined() + String(key).uppercased(with: locale)
    }
}
