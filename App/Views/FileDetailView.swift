import SwiftUI

/// The selected item's Get Info block: name, full path, then the card rows of `FileDetail.rows` (files: Size and
/// Modified; folders: Kind and Modified).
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
        detail.rows.map { row in
            (Self.title(of: row.key), Text(verbatim: row.value))
        }
    }

    private static func title(of key: FileDetailRow.Key) -> Text {
        switch key {
        case .kind: Text("detail.kind", tableName: "Workspace")
        case .size: Text("detail.size", tableName: "Workspace")
        case .modified: Text("detail.modified", tableName: "Workspace")
        }
    }
}
