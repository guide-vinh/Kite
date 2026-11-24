import Foundation

/// The shortcuts of one keymap preset: a pure value built by `ShortcutRegistry`.
struct Keymap: Equatable, Sendable {
    let preset: KeymapPreset
    /// At most one binding per action; an action without a binding is unbound in this preset.
    let bindings: [ShortcutBinding]

    /// The action's key combination, or `nil` when the action has no key in this preset (its menu item, if any,
    /// stays, without a key equivalent).
    func shortcut(for action: ShortcutAction) -> Shortcut? {
        bindings.first { $0.action == action }?.shortcut
    }

    /// The key the action's main-menu item gets: `shortcut(for:)`, except that a `.globalExceptTerminal` key without ⌘
    /// is withheld while a terminal view has keyboard focus, so the program in it receives the key (step 50 A7).
    func menuShortcut(for action: ShortcutAction, terminalFocused: Bool) -> Shortcut? {
        guard let binding = bindings.first(where: { $0.action == action }) else {
            return nil
        }
        let yields = terminalFocused && binding.context == .globalExceptTerminal
            && !binding.shortcut.modifiers.contains(.command)
        return yields ? nil : binding.shortcut
    }

    /// The keys of a fixed key as this preset lists it in Settings → Keymap ("⇧⇧" for Search Everywhere). Every preset
    /// lists every fixed key (`KeymapTable`), with the same keys.
    func displayText(for fixed: FixedShortcut, bundle: Bundle = .main, locale: Locale = .current) -> String {
        fixed.displayText(bundle: bundle, locale: locale)
    }

    /// Every pair of bindings with the same key combination in overlapping contexts (`ShortcutContext.overlaps`),
    /// then every binding that uses a reserved system key. Empty for a valid keymap.
    func conflicts(reserved: Set<Shortcut> = ShortcutRegistry.reservedSystemShortcuts) -> [ShortcutConflict] {
        var conflicts: [ShortcutConflict] = []
        for (index, first) in bindings.enumerated() {
            for second in bindings[(index + 1)...]
                where first.shortcut == second.shortcut && first.context.overlaps(second.context)
            {
                conflicts.append(.duplicate(first, second))
            }
        }
        conflicts += bindings.filter { reserved.contains($0.shortcut) }.map(ShortcutConflict.reserved)
        return conflicts
    }
}
