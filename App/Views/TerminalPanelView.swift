import SwiftUI

/// The workspace's bottom panel: terminal tabs over the selected tab's terminal.
///
/// Every tab's content stays in a `ZStack` while the tab exists; only the selected one is visible. Session views are
/// therefore never recreated when switching tabs (they are owned by the sessions anyway).
struct TerminalPanelView: View {
    let viewModel: TerminalTabsViewModel

    var body: some View {
        VStack(spacing: 0) {
            if viewModel.showsFallbackNotice {
                TerminalFallbackNoticeView {
                    viewModel.dismissFallbackNotice()
                }
                Divider()
            }
            content
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .textBackgroundColor))
        .task {
            await viewModel.activate()
        }
    }

    @ViewBuilder private var content: some View {
        if viewModel.isLoading {
            TerminalLoadingView()
        } else if viewModel.tabs.isEmpty {
            TerminalEmptyStateView(canCreateTab: viewModel.canCreateTab) {
                viewModel.newTab()
            }
        } else {
            TerminalTabBarView(viewModel: viewModel)
            Divider()
            ZStack {
                ForEach(viewModel.tabs) { tab in
                    let isSelected = tab.id == viewModel.selectedTabID
                    TerminalTabContentView(tab: tab, isSelected: isSelected) {
                        viewModel.restart(id: tab.id)
                    } onFocusChange: { isFocused in
                        viewModel.updateFocus(tabID: tab.id, isFocused: isFocused)
                    }
                    .opacity(isSelected ? Layout.fullOpacity : Layout.hiddenOpacity)
                    .allowsHitTesting(isSelected)
                    .accessibilityHidden(!isSelected)
                }
            }
        }
    }
}
