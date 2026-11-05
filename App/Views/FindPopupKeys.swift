import SwiftUI

/// What the Find in Files popup does with the keys of its query field (`FindQueryBar`): ↑/↓ move the selection over
/// the result lines, Return opens the selected line and closes, ⌘↩ / ⇧↩ open it and keep the popup open, Esc closes.
struct FindPopupKeys {
    /// The keys the field hands to the popup; other keys edit the query.
    static let handledKeys: Set<KeyEquivalent> = [.upArrow, .downArrow, .return, .escape]
    /// The modifiers that keep the popup open on Return.
    static let keepOpenModifiers: EventModifiers = [.command, .shift]

    let move: (Int) -> Void
    /// Return; the flag is `true` when the popup stays open.
    let confirm: (Bool) -> Void
    let cancel: () -> Void

    /// Performs `press` (one of `handledKeys`).
    func handle(_ press: KeyPress) -> KeyPress.Result {
        switch press.key {
        case .upArrow:
            move(-1)
        case .downArrow:
            move(1)
        case .return:
            confirm(!press.modifiers.isDisjoint(with: Self.keepOpenModifiers))
        case .escape:
            cancel()
        default:
            return .ignored
        }
        return .handled
    }
}
