import SwiftUI

/// The terminal panel's header (Floating Glass spec §2, handoff 5): 36 pt on the terminal surface, no strip fill and no
/// hairline. Left to right: the pills (`TerminalTabButton`, 24 pt, the first at x 8, 2 pt apart), then the 24 × 24 New
/// Tab ("+") button right after the last pill. Pills are natural-width up to a maximum and shrink equally when space
/// runs out; once they reach their minimum width they scroll and "+" is pinned at the header's trailing edge
/// (`TerminalTabStripLayout`). The selected pill's raised plate moves to the new pill over 180 ms (`Motion.chipMove`),
/// cross-fading in place with Reduce Motion. The branch is not here: it is in the sidebar header.
struct TerminalTabBarView: View {
    let viewModel: TerminalTabsViewModel

    @Namespace private var chipNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.palette) private var palette

    var body: some View {
        GeometryReader { proxy in
            let available = proxy.size.width - 2 * Layout.terminalHeaderLeadingInset
            tabArea(TerminalTabStripLayout(
                available: available, count: viewModel.tabs.count, spacing: Layout.terminalPillSpacing
            ))
            .padding(.horizontal, Layout.terminalHeaderLeadingInset)
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .leading)
        }
        .frame(height: Layout.terminalHeaderHeight)
    }

    /// The pills and "+": inline while they fit; otherwise the pills scroll and "+" stays at the area's trailing edge.
    private func tabArea(_ layout: TerminalTabStripLayout) -> some View {
        HStack(spacing: Layout.terminalPillSpacing) {
            if layout.tabsOverflow {
                ScrollView(.horizontal, showsIndicators: false) {
                    tabRow(maxWidth: layout.tabMaximumWidth)
                }
                newTabButton
            } else {
                tabRow(maxWidth: layout.tabMaximumWidth)
                newTabButton
                Spacer(minLength: 0)
            }
        }
    }

    private func tabRow(maxWidth: CGFloat) -> some View {
        HStack(spacing: Layout.terminalPillSpacing) {
            ForEach(viewModel.tabs) { tab in
                TerminalTabButton(
                    tab: tab,
                    isSelected: tab.id == viewModel.selectedTabID,
                    chipNamespace: chipNamespace
                ) {
                    viewModel.select(id: tab.id)
                } onClose: {
                    viewModel.requestCloseTab(id: tab.id)
                }
                .chipWidth(minimum: Layout.terminalTabMinWidth, maximum: maxWidth)
            }
        }
        .frame(height: Layout.terminalHeaderHeight)
        .animation(Motion.chipMove(reduceMotion: reduceMotion), value: viewModel.selectedTabID)
    }

    /// The New Tab button (24 × 24, no separator).
    private var newTabButton: some View {
        Button {
            viewModel.newTab()
        } label: {
            Image(systemName: SymbolName.newTab)
                .font(Typography.terminalNewTab)
                .foregroundStyle(palette.secondaryLabel)
                .frame(width: Layout.terminalNewTabButtonSize, height: Layout.terminalNewTabButtonSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .disabled(!viewModel.canCreateTab)
        .accessibilityLabel(Text("terminal.newTab", tableName: "Terminal"))
        .help(NewTabHelpText.text())
    }
}
