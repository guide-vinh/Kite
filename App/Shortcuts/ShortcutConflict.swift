/// A problem `Keymap.conflicts()` finds in a keymap.
enum ShortcutConflict: Hashable, Sendable {
    /// Two bindings share a key combination in overlapping contexts, so one key press could mean either.
    case duplicate(ShortcutBinding, ShortcutBinding)
    /// A binding uses a key the system or the standard menus own (`ShortcutRegistry.reservedSystemShortcuts`).
    case reserved(ShortcutBinding)
}
