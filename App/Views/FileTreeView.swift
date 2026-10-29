import SwiftUI

/// The file tree: an options row and a lazy `List` of the view model's flat visible rows.
struct FileTreeView: View {
    let viewModel: FileTreeViewModel
    let selection: Binding<URL?>

    var body: some View {
        VStack(spacing: 0) {
            FileTreeOptionsBar(viewModel: viewModel)
            Divider()
            if viewModel.isRootLoaded, viewModel.rows.isEmpty {
                Text("tree.empty", tableName: "Workspace")
                    .foregroundStyle(.secondary)
                    .padding(Layout.panePadding)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(selection: selection) {
                    ForEach(viewModel.rows) { row in
                        FileTreeRowView(row: row) {
                            Task { await viewModel.toggleExpansion(of: row.node) }
                        }
                        .tag(row.id)
                    }
                }
                .listStyle(.sidebar)
            }
        }
    }
}
