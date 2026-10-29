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
}
