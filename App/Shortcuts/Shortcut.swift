import AppKit
import SwiftUI

/// A key combination: one key character plus a set of modifier keys. The key is a character as AppKit reports it
/// without modifiers: a printable character, or one of AppKit's function-key characters (`NSF12FunctionKey`,
/// `NSUpArrowFunctionKey`, ...), which SwiftUI's `KeyEquivalent` and `NSMenuItem.keyEquivalent` take as they are.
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

    /// The modifiers a shortcut compares; others (Caps Lock, Fn and the numeric-pad flag AppKit sets on arrow and
    /// function keys) are ignored.
    private static let comparedModifiers: EventModifiers = [.command, .shift, .option, .control]

    /// What `onKeyPress` reports for the ⌫ key: U+007F, the character AppKit's event carries, not
    /// `KeyEquivalent.delete` (U+0008), which it never sends (measured with real key events, `GitChangesKeyTests`,
    /// `FileTreeTrashKeyTests`).
    static let pressedDelete = KeyEquivalent("\u{7F}")

    /// What an `onKeyPress` handler listens for to hear this shortcut.
    var pressedKeys: Set<KeyEquivalent> {
        keyEquivalent == .delete ? [.delete, Self.pressedDelete] : [keyEquivalent]
    }

    /// Whether a SwiftUI key press (`onKeyPress`) of `key` with `modifiers` is this shortcut.
    func matches(key pressed: KeyEquivalent, modifiers pressedModifiers: EventModifiers) -> Bool {
        let compared = Self.comparedModifiers
        let key = pressed == Self.pressedDelete ? KeyEquivalent.delete : pressed
        return key == keyEquivalent
            && pressedModifiers.intersection(compared) == eventModifiers.intersection(compared)
    }

    /// The key as an `NSMenuItem.keyEquivalent` (for the hidden AppKit alias items).
    var menuKeyEquivalent: String {
        String(key)
    }

    /// The shortcut as menus show it, e.g. "⌘O", "⇧⌘T", "⌘⌫", "⌥F12" or "⌥⇧↑" (modifier glyphs in the system order
    /// ⌃⌥⇧⌘, then the key: ↩ Return, ⌫ Delete, ⇥ Tab, ↑ / ↓ arrows, esc Escape, ⇞ / ⇟ Page Up / Down, ↖ / ↘ Home /
    /// End, F1-F35 function keys, "backtick" for `, otherwise the character in upper case). Used where
    /// `.keyboardShortcut` draws no hint (the Welcome screen, tooltips, Settings → Keymap, the popup key caps).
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
        case KeyEquivalent.tab.character:
            String(localized: "shortcut.key.tab", bundle: bundle, locale: locale)
        case KeyEquivalent.upArrow.character:
            String(localized: "shortcut.key.upArrow", bundle: bundle, locale: locale)
        case KeyEquivalent.downArrow.character:
            String(localized: "shortcut.key.downArrow", bundle: bundle, locale: locale)
        case KeyEquivalent.escape.character:
            String(localized: "shortcut.key.escape", bundle: bundle, locale: locale)
        case KeyEquivalent.pageUp.character:
            String(localized: "shortcut.key.pageUp", bundle: bundle, locale: locale)
        case KeyEquivalent.pageDown.character:
            String(localized: "shortcut.key.pageDown", bundle: bundle, locale: locale)
        case KeyEquivalent.home.character:
            String(localized: "shortcut.key.home", bundle: bundle, locale: locale)
        case KeyEquivalent.end.character:
            String(localized: "shortcut.key.end", bundle: bundle, locale: locale)
        case Self.graveKey:
            String(localized: "shortcut.key.grave", bundle: bundle, locale: locale)
        default:
            functionKeyText(bundle: bundle, locale: locale) ?? String(key).uppercased(with: locale)
        }
    }

    /// The ` key (left of 1). Its glyph is a faint tick at the top of a key cap, so it is named, as esc is (VINITS).
    static let graveKey: Character = "`"

    /// "F12" for AppKit's `NSF12FunctionKey` character (F1-F35), `nil` for any other key.
    private func functionKeyText(bundle: Bundle, locale: Locale) -> String? {
        guard let number = Self.functionKeyNumber(of: key) else {
            return nil
        }
        return String(localized: "shortcut.key.function \(number)", bundle: bundle, locale: locale)
    }

    /// The number of a function-key character (1 for `NSF1FunctionKey` ... 35 for `NSF35FunctionKey`), else `nil`.
    static func functionKeyNumber(of key: Character) -> Int? {
        guard key.unicodeScalars.count == 1, let scalar = key.unicodeScalars.first else {
            return nil
        }
        let value = Int(scalar.value)
        guard (NSF1FunctionKey ... NSF35FunctionKey).contains(value) else {
            return nil
        }
        return value - NSF1FunctionKey + 1
    }
}
