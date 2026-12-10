import AppKit

/// Window > Next / Previous Project (⌘` / ⇧⌘`, CMDBACKTICK): one step through the open projects in rail order,
/// wrapping around at either end.
enum ProjectCycleDirection: Equatable {
    case next
    case previous

    /// The physical key left of "1" on ANSI keyboards (`kVK_ANSI_Grave`), the key the system's "Move focus to next
    /// window" uses. Matched by key code, so the shortcut works whatever character the layout or input method puts on
    /// that key (Vietnamese, dead keys).
    static let graveKeyCode: UInt16 = 50

    /// The modifiers that count: Caps Lock, Fn and the numeric-pad flag do not change the meaning.
    private static let relevantModifiers: NSEvent.ModifierFlags = [.command, .shift, .option, .control]

    /// The key character of the grave key in a `Shortcut` (`ShortcutRegistry.nextProject`).
    static let graveKey: Character = "`"

    /// The direction of a key-down with `keyCode` and `modifiers` under the keymap's Next / Previous Project bindings
    /// (audit 0.1.10 D5): a binding on the grave key is matched by key code with exactly its modifiers; an unbound
    /// direction, or one bound to another key (its menu item handles that key), is never matched here.
    init?(
        keyCode: UInt16, modifiers: NSEvent.ModifierFlags,
        next: Shortcut? = ShortcutRegistry.nextProject, previous: Shortcut? = ShortcutRegistry.previousProject
    ) {
        guard keyCode == Self.graveKeyCode else {
            return nil
        }
        let pressed = modifiers.intersection(Self.relevantModifiers)
        let matches = { (shortcut: Shortcut?) in
            shortcut.map { $0.key == Self.graveKey && $0.modifierFlags.intersection(Self.relevantModifiers) == pressed }
                ?? false
        }
        if matches(next) {
            self = .next
        } else if matches(previous) {
            self = .previous
        } else {
            return nil
        }
    }

    /// The direction under `keymap`'s bindings.
    init?(keyCode: UInt16, modifiers: NSEvent.ModifierFlags, keymap: Keymap) {
        self.init(
            keyCode: keyCode, modifiers: modifiers,
            next: keymap.shortcut(for: .nextProject), previous: keymap.shortcut(for: .previousProject)
        )
    }

    /// The project one step from `current` in `urls` (rail order), wrapping around; `nil` with fewer than two projects
    /// or when `current` is not among them.
    func neighbor(of current: URL, in urls: [URL]) -> URL? {
        guard urls.count > 1, let index = urls.firstIndex(of: current) else {
            return nil
        }
        let step = self == .next ? 1 : urls.count - 1
        return urls[(index + step) % urls.count]
    }
}
