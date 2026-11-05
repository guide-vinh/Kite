import SwiftUI

/// One key cap hint under an empty state (spec §2: "⌘P Open file"): the shortcut, read from `ShortcutRegistry`, and
/// what it does.
struct EmptyStateHint: Identifiable {
    let action: ShortcutAction
    let title: Text

    var id: ShortcutAction {
        action
    }

    /// The key cap's text, as menus show it ("⌘P").
    var keyCapText: String {
        ShortcutRegistry.shortcut(for: action).displayText()
    }
}
