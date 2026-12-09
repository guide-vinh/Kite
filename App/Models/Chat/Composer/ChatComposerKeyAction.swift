import AppKit
import SwiftUI

/// What a key pressed in the Chat composer does (CHATSEND), from `ShortcutRegistry`'s composer keys. Pure.
enum ChatComposerKeyAction: Equatable {
    /// ↩ or ⌘↩: send the message.
    case send
    /// ⇧↩ or ⌥↩: a line break in the message.
    case newline
    /// ⌘.: the Stop button's action (Esc in the session).
    case stop
    /// Esc alone: nothing (never an interrupt; the text view's completion popup is not wanted either).
    case ignore
    /// Anything else: the text view handles it.
    case passThrough

    /// The keypad's Enter (`NSEnterCharacter`), which sends as ↩ does.
    static let keypadEnter: Character = "\u{03}"

    /// The action of a key `key` (the event's characters without modifiers) with `flags`. While the input method
    /// composes text (Vietnamese Telex, Japanese, …) every key is the input method's, so ↩ commits the composition.
    static func action(key: Character?, flags: NSEvent.ModifierFlags, hasMarkedText: Bool) -> Self {
        guard !hasMarkedText, var key else {
            return .passThrough
        }
        if key == keypadEnter {
            key = KeyEquivalent.return.character
        }
        let pressed = Shortcut(key: key, modifiers: modifiers(of: flags))
        switch pressed {
        case ShortcutRegistry.chatSend, ShortcutRegistry.chatSendAlternate: return .send
        case ShortcutRegistry.chatNewline, ShortcutRegistry.chatNewlineAlternate: return .newline
        case ShortcutRegistry.chatStop: return .stop
        case Shortcut(key: KeyEquivalent.escape.character, modifiers: []): return .ignore
        default: return .passThrough
        }
    }

    /// The compared modifiers of `flags` (Caps Lock, Fn and the numeric-pad flag are ignored).
    private static func modifiers(of flags: NSEvent.ModifierFlags) -> Set<ShortcutModifier> {
        Set(ShortcutModifier.allCases.filter { flags.contains($0.modifierFlag) })
    }
}
