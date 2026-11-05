/// One entry of a keymap: an action, its key combination and where the key acts.
struct ShortcutBinding: Hashable, Sendable {
    let action: ShortcutAction
    let shortcut: Shortcut
    let context: ShortcutContext
}
