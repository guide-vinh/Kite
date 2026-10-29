import SwiftUI

/// The selected file's name, full path, size and modification date (folders: name, path and "Folder").
struct FileDetailView: View {
    let detail: FileDetail

    var body: some View {
        VStack(spacing: Layout.fileDetailSpacing) {
            Image(systemName: detail.isDirectory ? SymbolName.folder : SymbolName.file)
                .font(.system(size: Layout.fileDetailIconSize))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(verbatim: detail.name)
                .font(.title)
            Text(verbatim: detail.path)
                .foregroundStyle(.secondary)
            Grid(alignment: .leading, horizontalSpacing: Layout.fileDetailSpacing) {
                if detail.isDirectory {
                    row(
                        label: Text("detail.kind", tableName: "Workspace"),
                        value: Text("detail.folder", tableName: "Workspace")
                    )
                }
                if let size = detail.size {
                    row(label: Text("detail.size", tableName: "Workspace"), value: Text(verbatim: size))
                }
                if let modified = detail.modified {
                    row(label: Text("detail.modified", tableName: "Workspace"), value: Text(verbatim: modified))
                }
            }
        }
        .textSelection(.enabled)
        .multilineTextAlignment(.center)
        .padding(Layout.panePadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .textBackgroundColor))
    }

    private func row(label: Text, value: Text) -> some View {
        GridRow {
            label
                .foregroundStyle(.secondary)
                .gridColumnAlignment(.trailing)
            value
        }
    }
}
