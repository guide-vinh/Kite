import SwiftUI

/// Settings > Shell (step 50 split of Settings > Terminal, DECISIONS 2026-11-14): how the shell in a terminal tab
/// behaves. The Behaviour group first, for daily use (`TerminalBehaviorSettingsSection`: Shift-Return new line, folder
/// of new tabs, copy on select), then the engine group last (`TerminalEngineSettingsSection`: Kite terminal, Option as
/// Meta, scrollback, scroll to bottom on input). The looks (theme, font, cursor, preview) stay in Settings > Terminal.
/// Both sections read their view models from the environment (set by the Settings scene).
struct ShellSettingsView: View {
    var body: some View {
        SettingsPane {
            TerminalBehaviorSettingsSection()
            TerminalEngineSettingsSection()
        }
    }
}
