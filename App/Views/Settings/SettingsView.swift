import SwiftUI

/// The Settings window (opened with ⌘, by the system Settings scene; Floating Glass spec §2, handoff item 12):
/// 680 × 520 on the glass shell, the tab chips (`SettingsTabBar`: General, Editor, Appearance, Terminal, Shell,
/// Keymap) in a 52 pt row right below the title bar, and the tab's body as one floating panel (`SettingsPane`) inside
/// the 8 pt gutters. The title bar is transparent with only the glass shell under it (`WindowChromeConfigurator`, the
/// Welcome look: no toolbar); the tab bar and the pane keep the top safe area, because the window's title bar draws
/// over anything placed under it (0.1.1 PO report: the tab glyphs sat there, behind the traffic lights' row, barely
/// visible, with the chip shown only around the label). Every control writes its setting at once (no OK /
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
        .background(alignment: .top) {
            // The title band over the glass acts as the title bar (`TitlebarDoubleClickMonitor` reads the action at
            // the click); over bare SwiftUI content AppKit ran the action it read at launch (TITLEZOOM5). The strip
            // sits at the content's top and reaches up under the title bar.
            WindowDragStrip()
                .frame(height: Layout.titlebarHeightWithoutToolbar)
                .ignoresSafeArea(edges: .top)
        }
        .background {
            ShellGlassBackground()
                .ignoresSafeArea()
        }
        .background {
            WindowChromeConfigurator(chrome: .welcome) { _ in }
        }
        .frame(
            width: scale.length(Layout.settingsWindowWidth),
            height: Layout.settingsContentHeight(at: scale) // The window adds the title bar above it.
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
