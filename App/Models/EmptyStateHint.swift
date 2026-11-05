import SwiftUI

/// One key cap hint under an empty state (spec §2: "⌘P Open file"): the shortcut, read from the active keymap preset,
/// and what it does.
struct EmptyStateHint: Identifiable {
    let action: ShortcutAction
    let title: Text

    var id: ShortcutAction {
        action
    }

    /// The key cap's text in `keymap`, as menus show it ("⌘P"); `nil` when the action has no key in that preset.
    func keyCapText(in keymap: Keymap) -> String? {
        keymap.shortcut(for: action)?.displayText()
    }
}
