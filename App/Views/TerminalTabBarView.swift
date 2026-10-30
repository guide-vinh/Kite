import SwiftUI

/// The terminal tab strip (34 pt, `TabStripBackground`): left-aligned natural-width tabs up to a maximum, shrinking
/// equally when space runs out (scrolling once they reach their minimum width), then the branch accessory and the
/// 36 pt New Tab button.
struct TerminalTabBarView: View {
    let viewModel: TerminalTabsViewModel
    /// The branch item before the New Tab button; `nil` hides it (no repository).
    let branch: BranchAccessory?

    @Namespace private var indicatorNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            GeometryReader { proxy in
                let maxWidth = TerminalTabWidth.maximumWidth(
                    available: proxy.size.width,
                    count: viewModel.tabs.count
                )
                ScrollView(.horizontal, showsIndicators: false) {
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
                                viewModel.closeTab(id: tab.id)
                            }
                            .frame(minWidth: Layout.terminalTabMinWidth, maxWidth: maxWidth)
                            .fixedSize(horizontal: true, vertical: false)
                        }
                    }
                    .frame(height: proxy.size.height)
                    .frame(minWidth: proxy.size.width, alignment: .leading)
                    .animation(Motion.tabIndicator(reduceMotion: reduceMotion), value: viewModel.selectedTabID)
                    .background(alignment: .bottom) {
                        // The strip's bottom hairline under every tab; the active tab's accent line covers it.
                        Palette.separator.frame(height: Layout.hairlineWidth)
                    }
                }
            }
            trailingControls
        }
        .frame(height: Layout.terminalTabBarHeight)
        .background(Palette.tabStripBackground)
    }

    /// The fixed controls after the tabs: the branch accessory (if any), then the New Tab button (the only one with a
    /// leading separator).
    private var trailingControls: some View {
        HStack(spacing: 0) {
            if let branch {
                TerminalBranchAccessoryView(accessory: branch)
            }
            newTabButton
        }
    }

    private var newTabButton: some View {
        Button {
            viewModel.newTab()
        } label: {
            Image(systemName: SymbolName.newTab)
                .foregroundStyle(Palette.secondaryLabel)
                .frame(width: Layout.terminalNewTabButtonWidth, height: Layout.terminalTabBarHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .disabled(!viewModel.canCreateTab)
        .overlay(alignment: .leading) {
            Palette.separator.frame(width: Layout.hairlineWidth)
        }
        .overlay(alignment: .bottom) {
            Palette.separator.frame(height: Layout.hairlineWidth)
        }
        .accessibilityLabel(Text("terminal.newTab", tableName: "Terminal"))
        .help(Text("terminal.newTab", tableName: "Terminal"))
    }
}
