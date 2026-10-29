import SwiftUI

/// The selected file's Get Info block: name, full path, then Kind, Size and Modified when known.
struct FileDetailView: View {
    let detail: FileDetail
    let icons: FileIconStore

    var body: some View {
        FileInfoBlockView(
            icon: detail.icon,
            icons: icons,
            name: detail.name,
            path: detail.path,
            details: details
        )
    }

    private var details: [(key: Text, value: Text)] {
        var rows: [(key: Text, value: Text)] = []
        if let kind = detail.kind {
            rows.append((Text("detail.kind", tableName: "Workspace"), Text(verbatim: kind)))
        }
        if let size = detail.size {
            rows.append((Text("detail.size", tableName: "Workspace"), Text(verbatim: size)))
        }
        if let modified = detail.modified {
            rows.append((Text("detail.modified", tableName: "Workspace"), Text(verbatim: modified)))
        }
        return rows
    }
}
