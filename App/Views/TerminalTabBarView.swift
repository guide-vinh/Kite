import SwiftUI

/// The terminal panel's header (Floating Glass spec §2, handoff 5): 36 pt on the terminal surface, no strip fill and no
/// hairline. Left to right: the pills (`TerminalTabButton`, 24 pt, the first at x 8, 2 pt apart), then the 24 × 24 New
/// Tab ("+"), New AI Session (sparkle) and Maximize Terminal (`TerminalMaximizeButton`, when `maximize` is given)
/// buttons right after the last pill, then (maximized, when another project of the window rang) the bell button
/// (`TerminalBellJumpButton`). Pills are natural-width up to a maximum
/// and shrink equally when space runs out; once they reach their minimum width they scroll and the buttons are pinned
/// at the header's trailing edge (`TerminalTabStripLayout`). The selected pill's raised plate moves to the new pill
/// over 180 ms (`Motion.chipMove`), cross-fading in place with Reduce Motion. The branch is not here: it is in the
/// sidebar header.
struct TerminalTabBarView: View {
    let viewModel: TerminalTabsViewModel
    /// Snapshots only: draws a bell flash at its peak (a render cannot show the motion).
    var freezesBellFlash = false
    /// The Maximize Terminal button's state and action; `nil`: no button (a strip shown on its own).
    var maximize: TerminalMaximizeControl?
    /// Extra room before the first pill: the traffic lights' width while the terminal is maximized (the header is
    /// then the window's top row).
    var leadingInset: CGFloat = 0

    @Namespace private var chipNamespace
    @Environment(\.uiScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.palette) private var palette
    @Environment(\.keymap) private var keymap

    var body: some View {
        GeometryReader { proxy in
            let available = proxy.size.width - 2 * scale.length(Layout.terminalHeaderLeadingInset) - leadingInset
            tabArea(TerminalTabStripLayout(
                available: available,
                count: viewModel.tabs.count,
                minimumTabWidth: scale.length(Layout.terminalTabMinWidth),
                maximumTabWidth: scale.length(Layout.terminalTabMaxWidth),
                newTabWidth: buttonsWidth,
                spacing: scale.length(Layout.terminalPillSpacing)
            ))
            .padding(.horizontal, scale.length(Layout.terminalHeaderLeadingInset))
            .padding(.leading, leadingInset)
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .leading)
        }
        .frame(height: scale.length(Layout.terminalHeaderHeight))
    }

    /// The pills and the buttons: inline while they fit; otherwise the pills scroll and the buttons stay at the area's
    /// trailing edge.
    private func tabArea(_ layout: TerminalTabStripLayout) -> some View {
        HStack(spacing: scale.length(Layout.terminalPillSpacing)) {
            if layout.tabsOverflow {
                ScrollView(.horizontal, showsIndicators: false) {
                    tabRow(maxWidth: layout.tabMaximumWidth)
                }
                headerButtons
            } else {
                tabRow(maxWidth: layout.tabMaximumWidth)
                headerButtons
                Spacer(minLength: 0)
            }
        }
    }

    private func tabRow(maxWidth: CGFloat) -> some View {
        HStack(spacing: scale.length(Layout.terminalPillSpacing)) {
            ForEach(viewModel.tabs) { tab in
                TerminalTabButton(
                    tab: tab,
                    isSelected: tab.id == viewModel.selectedTabID,
                    isClaude: viewModel.isClaudeTab(tab.id),
                    freezesBellFlash: freezesBellFlash,
                    chipNamespace: chipNamespace
                ) {
                    viewModel.select(id: tab.id)
                } onClose: {
                    viewModel.requestCloseTab(id: tab.id)
                }
                .chipWidth(minimum: scale.length(Layout.terminalTabMinWidth), maximum: maxWidth)
            }
        }
        .frame(height: scale.length(Layout.terminalHeaderHeight))
        .animation(Motion.chipMove(reduceMotion: reduceMotion), value: viewModel.selectedTabID)
    }

    @ViewBuilder private var headerButtons: some View {
        newTabButton
        newAISessionButton
        if let maximize {
            TerminalMaximizeButton(control: maximize)
            if let jump = maximize.bellJump {
                TerminalBellJumpButton(jump: jump)
            }
        }
    }

    /// The room the buttons after the pills take (with the maximized header's bell button when it shows).
    private var buttonsWidth: CGFloat {
        let bell = maximize?.bellJump == nil ? 0 : scale.length(Layout.terminalHeaderBellButtonWidth)
        return scale.length(Layout.terminalHeaderButtonsWidth) + bell
    }

    /// The New Tab button (a 24 × 24 icon button with a 14 pt glyph, no separator).
    private var newTabButton: some View {
        Button {
            viewModel.newTab()
        } label: {
            Image(systemName: SymbolName.newTab)
                .uiFont(Typography.terminalNewTab)
        }
        .buttonStyle(IconButtonStyle(surface: .panel))
        .disabled(!viewModel.canCreateTab)
        .accessibilityLabel(Text("terminal.newTab", tableName: "Terminal"))
        .help(NewTabHelpText.text(keymap: keymap))
    }

    /// The New AI Session button: the same 24 × 24 icon button, with the sparkle that marks an AI tab. While its tool
    /// check runs it is disabled (the icon button's disabled look; no layout change) and its tooltip and VoiceOver
    /// value say what it is checking for (brief 41 B3).
    private var newAISessionButton: some View {
        let checking = viewModel.aiToolBeingChecked.map { NewAISessionHelpText.checking(toolName: $0) }
        return Button {
            viewModel.newAISession()
        } label: {
            Image(systemName: SymbolName.claudeSparkle)
                .uiFont(Typography.terminalNewTab)
        }
        .buttonStyle(IconButtonStyle(surface: .panel))
        .disabled(!viewModel.canStartAISession)
        .accessibilityLabel(Text("terminal.newAISession", tableName: "Terminal"))
        .accessibilityValue(Text(verbatim: checking ?? ""))
        .help(checking ?? NewAISessionHelpText.text(keymap: keymap))
    }
}
