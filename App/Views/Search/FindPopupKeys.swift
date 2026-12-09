import AppKit
import SwiftUI

/// What the Find in Files popup does with the keys of its query field (`FindQueryBar`): ↑/↓ move the selection over
/// the result lines, Return opens the selected line and closes, ⌘↩ / ⇧↩ open it and keep the popup open, Esc closes.
/// Any modifiers: ⇧↑ moves the selection as ↑ does, and does not select text.
struct FindPopupKeys {
    /// The modifiers that keep the popup open on Return.
    static let keepOpenModifiers: NSEvent.ModifierFlags = [.command, .shift]

    let move: (Int) -> Void
    /// Return; the flag is `true` when the popup stays open.
    let confirm: (Bool) -> Void
    let cancel: () -> Void

    /// Performs the key of `event`; `false` when it is not one of the popup's: it then edits the query.
    func handle(_ event: NSEvent) -> Bool {
        handle(key: event.charactersIgnoringModifiers?.first, modifiers: event.modifierFlags)
    }

    func handle(key: Character?, modifiers: NSEvent.ModifierFlags) -> Bool {
        switch key {
        case KeyEquivalent.upArrow.character:
            move(-1)
        case KeyEquivalent.downArrow.character:
            move(1)
        case KeyEquivalent.return.character:
            confirm(!modifiers.isDisjoint(with: Self.keepOpenModifiers))
        case KeyEquivalent.escape.character:
            cancel()
        default:
            return false
        }
        return true
    }
}
