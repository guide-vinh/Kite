import SwiftUI

/// One key cap hint under an empty state (spec §2: "⇧⇧ Search everywhere", "⌘P Open file"): the keys, read from the
/// active keymap preset, and what they do.
struct EmptyStateHint: Identifiable {
    /// Where the hint's keys come from.
    enum Key: Hashable {
        /// A Kite action: its shortcut in the preset, if it has one.
        case action(ShortcutAction)
        /// A key the preset lists but cannot change (⇧⇧ Search Everywhere).
        case fixed(FixedShortcut)
    }

    let key: Key
    let title: Text

    var id: Key {
        key
    }

    /// The key cap's text in `keymap`, as menus and Settings → Keymap show it ("⌘P", "⇧⇧"); `nil` when the action has
    /// no key in that preset.
    func keyCapText(in keymap: Keymap, bundle: Bundle = .main, locale: Locale = .current) -> String? {
        switch key {
        case let .action(action):
            keymap.shortcut(for: action)?.displayText(bundle: bundle, locale: locale)
        case let .fixed(fixed):
            keymap.displayText(for: fixed, bundle: bundle, locale: locale)
        }
    }
}
