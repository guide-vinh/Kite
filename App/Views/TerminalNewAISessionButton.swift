import SwiftUI

/// The terminal header's New AI Session control (step 50 A2, Supervisor decision 5): the 24 × 24 sparkle, which starts
/// the last-used agent on one click, and right after it a narrow chevron that opens the agent menu
/// (`TerminalAgentMenuItems`: Claude Code, Codex, Custom); a right-click on the sparkle opens the same menu. While a
/// start's tool check runs, the sparkle's tooltip and VoiceOver value say what it is checking for (brief 41 B3); it
/// stays enabled, as the tab is already open and a second click opens another (UX1-10). Otherwise its tooltip names
/// the agent it starts. While the strip's pills scroll the chevron hides (`showsChevron`, step 50 W5: its room goes to
/// the pills); the right-click menu stays. The sparkle comes first, so the chevron coming or going never moves it.
/// The login shell is asked which agents it can run when the strip appears; the pointer coming
/// to the control re-reads the Settings values, so a change in Settings → General shows before the click.
struct TerminalNewAISessionButton: View {
    let viewModel: TerminalTabsViewModel
    /// The chevron shows (the strip's pills fit inline).
    var showsChevron = true
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.keymap) private var keymap
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: 0) {
            sparkle
            if showsChevron {
                chevron
            }
        }
        .onHover { inside in
            if inside {
                viewModel.refreshAgentSelection()
            }
        }
        .task {
            await viewModel.refreshAgentAvailability()
        }
    }

    private var menuItems: some View {
        TerminalAgentMenuItems(items: viewModel.agentMenuItems) { agent in
            viewModel.pickAgent(agent)
        }
    }

    private var sparkle: some View {
        let bundle = LocalizedBundle.bundle(for: locale)
        let checking = viewModel.aiToolBeingChecked.map {
            NewAISessionHelpText.checking(toolName: $0, bundle: bundle, locale: locale)
        }
        let help = NewAISessionHelpText.text(
            keymap: keymap, agent: viewModel.sparkleAgent, bundle: bundle, locale: locale
        )
        return Button {
            viewModel.newAISession()
        } label: {
            Image(systemName: SymbolName.claudeSparkle)
                .uiFont(Typography.terminalNewTab)
        }
        .buttonStyle(IconButtonStyle(surface: .panel))
        .takesFirstClick() // UX1-12, as New Tab.
        .disabled(!viewModel.canStartAISession)
        .accessibilityLabel(Text("terminal.newAISession", tableName: "Terminal"))
        .accessibilityValue(Text(verbatim: checking ?? viewModel.sparkleAgent.title(bundle: bundle, locale: locale)))
        .help(checking ?? help)
        .contextMenu { menuItems }
    }

    private var chevron: some View {
        let label = NewAISessionHelpText.chooseAgent(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
        return Menu {
            menuItems
        } label: {
            Image(systemName: SymbolName.terminalAgentMenu)
                .uiFont(Typography.terminalAgentChevron)
        }
        .menuStyle(.button)
        .buttonStyle(IconButtonStyle(surface: .panel, width: Layout.terminalAgentChevronWidth))
        .menuIndicator(.hidden)
        .tint(palette.secondaryLabel)
        .frame(width: scale.length(Layout.terminalAgentChevronWidth), height: scale.length(Layout.iconButtonSize))
        .disabled(!viewModel.canStartAISession)
        .accessibilityLabel(Text(verbatim: label))
        .help(label)
    }
}
