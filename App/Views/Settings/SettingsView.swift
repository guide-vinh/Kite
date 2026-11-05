import SwiftUI

/// The Settings window (opened with ⌘, by the system Settings scene): General, Appearance, Terminal and Keymap as
/// native toolbar tabs. Every control writes its setting at once (no OK / Apply); the shared settings model carries the
/// change to every open window and terminal. The shown tab is the app's Settings navigation (`navigation`), so Search
/// Everywhere can open Settings on a tab and focus a control (`.settingsControl(_:)`).
struct SettingsView: View {
    let general: GeneralSettingsViewModel
    let terminal: TerminalSettingsViewModel
    let keymap: KeymapSettingsViewModel
    @Bindable var navigation: SettingsNavigationViewModel

    var body: some View {
        TabView(selection: $navigation.selectedTab) {
            GeneralSettingsView(viewModel: general)
                .tabItem {
                    Label {
                        Text("settings.tab.general", tableName: "Settings")
                    } icon: {
                        Image(systemName: SymbolName.settingsGeneral)
                    }
                }
                .tag(SettingsTab.general)
            AppearanceSettingsView(appearance: terminal.appearance)
                .tabItem {
                    Label {
                        Text("settings.tab.appearance", tableName: "Settings")
                    } icon: {
                        Image(systemName: SymbolName.settingsAppearance)
                    }
                }
                .tag(SettingsTab.appearance)
            TerminalSettingsView(viewModel: terminal)
                .tabItem {
                    Label {
                        Text("settings.tab.terminal", tableName: "Settings")
                    } icon: {
                        Image(systemName: SymbolName.settingsTerminal)
                    }
                }
                .tag(SettingsTab.terminal)
            KeymapSettingsView(viewModel: keymap)
                .tabItem {
                    Label {
                        Text("settings.tab.keymap", tableName: "Settings")
                    } icon: {
                        Image(systemName: SymbolName.settingsKeymap)
                    }
                }
                .tag(SettingsTab.keymap)
        }
        .environment(navigation)
    }
}
