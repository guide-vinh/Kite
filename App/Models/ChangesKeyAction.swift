import SwiftUI

/// The keys the focused Changes list handles itself (`GitChangesListView.onKeyPress`), the same in every keymap. ↑↓ are
/// the list's own; ⌘A is `SelectAllKeyCatcher`'s, because the Edit menu's Select All would take it first.
enum ChangesKeyAction: Equatable, Sendable {
    case toggleStaged
    case discard
    case open

    private static let bindings: [(Shortcut, ChangesKeyAction)] = [
        (ShortcutRegistry.toggleStaged, .toggleStaged), (ShortcutRegistry.discardChanges, .discard),
        (ShortcutRegistry.openChange, .open),
    ]

    /// The keys to listen for.
    static let keys = Set(bindings.flatMap(\.0.pressedKeys))

    /// The list's action for a key press, or `nil` when it is none of the list's keys.
    static func action(key: KeyEquivalent, modifiers: EventModifiers) -> ChangesKeyAction? {
        bindings.first { $0.0.matches(key: key, modifiers: modifiers) }?.1
    }
}
