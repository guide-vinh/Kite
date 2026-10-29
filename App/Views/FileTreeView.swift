import SwiftUI

/// The Files tab: a lazy `List` of the view model's flat visible rows (the view options are in the sidebar's top
/// row, `SidebarHeaderView`).
struct FileTreeView: View {
    let viewModel: FileTreeViewModel
    let selection: Binding<URL?>
    let icons: FileIconStore

    var body: some View {
        VStack(spacing: 0) {
            if viewModel.isRootLoaded, viewModel.rows.isEmpty {
                EmptyStateView(
                    style: .compact,
                    systemImage: SymbolName.folder,
                    title: Text("tree.empty", tableName: "Workspace")
                )
            } else {
                List(selection: selection) {
                    ForEach(viewModel.rows) { row in
                        FileTreeRowView(row: row, icons: icons) {
                            Task { await viewModel.toggleExpansion(of: row.node) }
                        }
                        .tag(row.id)
                        .listRowInsets(Layout.sidebarRowInsets)
                    }
                }
                .listStyle(.sidebar)
                .scrollContentBackground(.hidden)
                .environment(\.defaultMinListRowHeight, Layout.treeRowHeight)
                .environment(\.sidebarRowSize, .small) // The medium sidebar default is taller than 24 pt.
            }
        }
    }
}
