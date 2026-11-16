import SwiftUI

/// The Settings window (opened with ⌘, by the system Settings scene; Floating Glass spec §2, handoff item 12):
/// 680 × 520 on the glass shell, the tab chips (`SettingsTabBar`: General, Editor, Appearance, Terminal, Shell,
/// Keymap) in the 52 pt title area beside the traffic lights, and the tab's body as one floating panel
/// (`SettingsPane`) inside the 8 pt gutters. The title bar is transparent with the content under it
/// (`WindowChromeConfigurator`, the Welcome look: no toolbar). Every control writes its setting at once (no OK /
/// Apply); the shared settings model carries the change to every open window and terminal. The shown tab is the app's
/// Settings navigation (`navigation`), so Search Everywhere can open Settings on a tab and focus a control
/// (`.settingsControl(_:)`).
struct SettingsView: View {
    let general: GeneralSettingsViewModel
    let terminal: TerminalSettingsViewModel
    let keymap: KeymapSettingsViewModel
    @Bindable var navigation: SettingsNavigationViewModel
    @Environment(\.uiScale) private var scale

    var body: some View {
        VStack(spacing: 0) {
            SettingsTabBar(selection: $navigation.selectedTab)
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
            width: scale.length(Layout.settingsWindowWidth),
            height: Layout.contentFrameHeight(windowHeight: Layout.settingsWindowHeight(at: scale))
        )
        .environment(navigation)
    }

    @ViewBuilder private var content: some View {
        switch navigation.selectedTab {
        case .general:
            GeneralSettingsView(viewModel: general)
        case .editor:
            EditorSettingsView(editor: terminal.appearance.editor, general: general)
        case .appearance:
            AppearanceSettingsView(appearance: terminal.appearance)
        case .terminal:
            TerminalSettingsView(viewModel: terminal)
        case .shell:
            ShellSettingsView()
        case .keymap:
            KeymapSettingsView(viewModel: keymap)
        }
    }
}
