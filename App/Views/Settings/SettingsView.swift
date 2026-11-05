import SwiftUI

/// The Settings window (opened with ⌘, by the system Settings scene; Floating Glass spec §2, handoff item 12):
/// 680 × 520 on the glass shell, the tab chips (`SettingsTabBar`) in the 52 pt title area beside the traffic lights,
/// and the tab's body as one floating panel (`SettingsPane`) inside the 8 pt gutters. The title bar is transparent
/// with the content under it (`WindowChromeConfigurator`, the Welcome look: no toolbar). Every control writes its
/// setting at once (no OK / Apply); the shared settings model carries the change to every open window and terminal.
struct SettingsView: View {
    let general: GeneralSettingsViewModel
    let terminal: TerminalSettingsViewModel
    @State private var tab: SettingsTab

    init(general: GeneralSettingsViewModel, terminal: TerminalSettingsViewModel, tab: SettingsTab = .general) {
        self.general = general
        self.terminal = terminal
        _tab = State(initialValue: tab)
    }

    var body: some View {
        VStack(spacing: 0) {
            SettingsTabBar(selection: $tab)
            content
                .padding([.horizontal, .bottom], Layout.panelGutter)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea() // Under the transparent title bar (full-size content).
        .background {
            ShellGlassBackground()
                .ignoresSafeArea()
        }
        .background {
            WindowChromeConfigurator(chrome: .welcome) { _ in }
        }
        .frame(
            width: Layout.settingsWindowWidth,
            height: Layout.contentFrameHeight(windowHeight: Layout.settingsWindowHeight)
        )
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
