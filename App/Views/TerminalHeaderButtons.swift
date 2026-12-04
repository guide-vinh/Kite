import SwiftUI

/// The terminal header's buttons right after the pills: the 24 × 24 New Tab ("+", a 14 pt glyph, no separator), New
/// AI Session (sparkle, and the agent chevron while the pills fit inline: `TerminalNewAISessionButton`) and, when
/// `maximize` is given, Show Terminals as Tabs (`TerminalLayoutButton`, when the control has it), Maximize Terminal
/// (`TerminalMaximizeButton`) and the maximized header's bell button
/// (`TerminalBellJumpButton`, when another project of the window rang).
struct TerminalHeaderButtons: View {
    let viewModel: TerminalTabsViewModel
    let maximize: TerminalMaximizeControl?
    /// The agent chevron shows (step 50 W5: hidden while the pills scroll).
    let showsAgentChevron: Bool

    @Environment(\.keymap) private var keymap
    @Environment(\.locale) private var locale

    var body: some View {
        newTabButton
        TerminalNewAISessionButton(viewModel: viewModel, showsChevron: showsAgentChevron)
        if let maximize {
            if let showAsTabs = maximize.showAsTabs {
                TerminalLayoutButton(target: .tabs, isEnabled: !viewModel.panelTabs.isEmpty, action: showAsTabs)
            }
            TerminalMaximizeButton(control: maximize)
            if let jump = maximize.bellJump {
                TerminalBellJumpButton(jump: jump)
            }
        }
    }

    private var newTabButton: some View {
        Button {
            viewModel.newTab()
        } label: {
            Image(systemName: SymbolName.newTab)
                .uiFont(Typography.terminalNewTab)
        }
        .buttonStyle(IconButtonStyle(surface: .panel))
        .takesFirstClick() // UX1-12 (a SwiftUI button already does; said here so it stays so).
        .disabled(!viewModel.canCreateTab)
        .accessibilityLabel(Text("terminal.newTab", tableName: "Terminal"))
        .help(NewTabHelpText.text(keymap: keymap, bundle: LocalizedBundle.bundle(for: locale), locale: locale))
    }
}
