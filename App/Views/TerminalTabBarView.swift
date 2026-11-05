import SwiftUI

/// The terminal tab strip (34 pt, `TabStripBackground`), left to right: left-aligned natural-width tabs up to a
/// maximum, the 36 pt New Tab ("+") button right after the last tab, empty space, then the branch accessory at the
/// trailing edge. Tabs shrink equally when space runs out; once they reach their minimum width they scroll and "+" is
/// pinned just before the branch accessory (`TerminalTabStripLayout`).
struct TerminalTabBarView: View {
    let viewModel: TerminalTabsViewModel
    /// The branch item at the strip's trailing edge; `nil` hides it (no repository).
    let branch: BranchAccessory?

    @Namespace private var indicatorNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.palette) private var palette
    @Environment(\.keymap) private var keymap

    var body: some View {
        HStack(spacing: 0) {
            GeometryReader { proxy in
                tabArea(TerminalTabStripLayout(available: proxy.size.width, count: viewModel.tabs.count))
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .leading)
            }
            if let branch {
                TerminalBranchAccessoryView(accessory: branch)
            }
        }
        .frame(height: Layout.terminalTabBarHeight)
        .background(alignment: .bottom) {
            // The strip's bottom hairline under the whole strip; the active tab's accent line covers it.
            palette.separator.frame(height: Layout.hairlineWidth)
        }
        .background(palette.tabStripBackground)
    }

    /// The tabs and "+": inline while they fit; otherwise the tabs scroll and "+" stays at the area's trailing edge.
    private func tabArea(_ layout: TerminalTabStripLayout) -> some View {
        HStack(spacing: 0) {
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
        HStack(spacing: 0) {
            ForEach(Array(viewModel.tabs.enumerated()), id: \.element.id) { index, tab in
                TerminalTabButton(
                    tab: tab,
                    isSelected: tab.id == viewModel.selectedTabID,
                    showsLeadingSeparator: index > 0,
                    indicatorNamespace: indicatorNamespace
                ) {
                    viewModel.select(id: tab.id)
                } onClose: {
                    viewModel.requestCloseTab(id: tab.id)
                }
                .frame(minWidth: Layout.terminalTabMinWidth, maxWidth: maxWidth)
                .fixedSize(horizontal: true, vertical: false)
            }
        }
        .frame(height: Layout.terminalTabBarHeight)
        .animation(Motion.tabIndicator(reduceMotion: reduceMotion), value: viewModel.selectedTabID)
    }

    /// The New Tab button, the strip's only control with a leading separator.
    private var newTabButton: some View {
        Button {
            viewModel.newTab()
        } label: {
            Image(systemName: SymbolName.newTab)
                .foregroundStyle(palette.secondaryLabel)
                .frame(width: Layout.terminalNewTabButtonWidth, height: Layout.terminalTabBarHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .disabled(!viewModel.canCreateTab)
        .overlay(alignment: .leading) {
            palette.separator.frame(width: Layout.hairlineWidth)
        }
        .accessibilityLabel(Text("terminal.newTab", tableName: "Terminal"))
        .help(NewTabHelpText.text(keymap: keymap))
    }
}
