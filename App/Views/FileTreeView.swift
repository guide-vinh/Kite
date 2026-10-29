import SwiftUI

/// The Files tab: a lazy `List` of the view model's flat visible rows (the view options are in the sidebar's top
/// row, `SidebarHeaderView`). `List` owns the selection (keyboard, accessibility); each row's look comes from
/// `RowSelectionStyle`: the Kite Sky fill behind it and the matching prominence for its text.
struct FileTreeView: View {
    let viewModel: FileTreeViewModel
    let selection: Binding<URL?>
    let icons: FileIconStore

    @FocusState private var isListFocused: Bool
    @Environment(\.controlActiveState) private var controlActiveState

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
                        let style = selectionStyle(of: row)
                        FileTreeRowView(row: row, icons: icons) {
                            Task { await viewModel.toggleExpansion(of: row.node) }
                        }
                        .environment(\.backgroundProminence, style.prominence)
                        .tag(row.id)
                        .listRowInsets(Layout.sidebarRowInsets)
                        .listRowBackground(SelectionBackgroundView(style: style))
                    }
                }
                .focused($isListFocused)
                .listStyle(.sidebar)
                .scrollContentBackground(.hidden)
                .environment(\.defaultMinListRowHeight, Layout.treeRowHeight)
                .environment(\.sidebarRowSize, .small) // The medium sidebar default is taller than 24 pt.
            }
        }
    }

    private func selectionStyle(of row: FileTreeRow) -> RowSelectionStyle {
        RowSelectionStyle(
            isSelected: row.id == selection.wrappedValue,
            isListFocused: isListFocused,
            isWindowKey: controlActiveState == .key
        )
    }
}
