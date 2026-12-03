import SwiftUI

/// Kite > Terms & Conditions…, right after Check for Updates… (TERMS): the terms read-only in their own window
/// (`TermsWindowContent`). No shortcut in any keymap preset (no `ShortcutAction`), so it is not in `ShortcutRegistry`.
/// Disabled while the launch dialog asks for them (it already shows them).
struct TermsCommands: Commands {
    let terms: TermsViewModel
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(after: .appInfo) {
            Button {
                openWindow(id: AppEnvironment.termsWindowID)
            } label: {
                Text("menu.app.terms")
            }
            .disabled(terms.needsAcceptance)
        }
    }
}
