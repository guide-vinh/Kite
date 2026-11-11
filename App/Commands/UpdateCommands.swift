import SwiftUI

/// Kite > Check for Updates…, right after About Kite. No shortcut in any keymap preset (no `ShortcutAction`), so it is
/// not in `ShortcutRegistry`; Search Everywhere's Actions list it from the menu. Disabled without an updater (Debug,
/// tests, a build without a feed or public key) and while a check is in progress.
struct UpdateCommands: Commands {
    let updates: UpdatesViewModel

    var body: some Commands {
        CommandGroup(after: .appInfo) {
            Button {
                updates.checkForUpdates()
            } label: {
                Text("menu.app.checkForUpdates")
            }
            .disabled(!updates.canCheckForUpdates)
        }
    }
}
