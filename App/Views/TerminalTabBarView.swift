import SwiftUI

/// The row of terminal tabs plus the New Tab button.
struct TerminalTabBarView: View {
    let viewModel: TerminalTabsViewModel

    var body: some View {
        HStack(spacing: Layout.terminalTabSpacing) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Layout.terminalTabSpacing) {
                    ForEach(viewModel.tabs) { tab in
                        TerminalTabButton(
                            tab: tab,
                            isSelected: tab.id == viewModel.selectedTabID
                        ) {
                            viewModel.select(id: tab.id)
                        } onClose: {
                            viewModel.closeTab(id: tab.id)
                        }
                    }
                }
            }
            Button {
                viewModel.newTab()
            } label: {
                Image(systemName: SymbolName.newTab)
            }
            .buttonStyle(.borderless)
            .disabled(!viewModel.canCreateTab)
            .accessibilityLabel(Text("terminal.newTab", tableName: "Terminal"))
            .help(Text("terminal.newTab", tableName: "Terminal"))
        }
        .padding(.horizontal, Layout.terminalTabBarPadding)
        .frame(height: Layout.terminalTabBarHeight)
        .background(.bar)
    }
}
