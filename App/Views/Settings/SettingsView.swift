import SwiftUI

/// The Settings window (opened with ⌘, by the system Settings scene): General, Appearance and Terminal, chosen in
/// Kite's own tab bar (`SettingsTabBar`; the native toolbar tabs drew the selected label invisible, Fable M3). Every
/// control writes its setting at once (no OK / Apply); the shared settings model carries the change to every open
/// window and terminal.
struct SettingsView: View {
    let general: GeneralSettingsViewModel
    let terminal: TerminalSettingsViewModel
    @State private var tab: SettingsTab
    @Environment(\.palette) private var palette

    init(general: GeneralSettingsViewModel, terminal: TerminalSettingsViewModel, tab: SettingsTab = .general) {
        self.general = general
        self.terminal = terminal
        _tab = State(initialValue: tab)
    }

    var body: some View {
        VStack(spacing: 0) {
            SettingsTabBar(selection: $tab)
            palette.separator
                .frame(height: Layout.hairlineWidth)
            content
        }
        .background(palette.contentBackground.ignoresSafeArea())
    }

    @ViewBuilder private var content: some View {
        switch tab {
        case .general:
            GeneralSettingsView(viewModel: general)
        case .appearance:
            AppearanceSettingsView(appearance: terminal.appearance)
        case .terminal:
            TerminalSettingsView(viewModel: terminal)
        }
    }
}
