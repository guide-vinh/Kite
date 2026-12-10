/// One row of Settings → Keymap: an action and its shortcut in the current preset.
struct KeymapRow: Identifiable, Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        /// A Kite action (`ShortcutAction`).
        case action(ShortcutAction)
        /// A key Kite does not own (e.g. ⌘, Settings…): listed, marked fixed.
        case fixed(FixedShortcut)
    }

    let kind: Kind
    /// The action's localized name.
    let title: String
    /// The shortcut as menus show it, or the localized "None" text when the action is unbound.
    let shortcutText: String
    /// The action has no key in this preset.
    let isUnbound: Bool

    var id: Kind {
        kind
    }

    var isFixed: Bool {
        if case .fixed = kind {
            return true
        }
        return false
    }
}
