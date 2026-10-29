import SwiftUI

/// One changed file in the git panel: path (or `original → path`) and its status label.
struct GitChangeRowView: View {
    let row: GitChangeRow

    var body: some View {
        HStack(spacing: Layout.gitRowSpacing) {
            Text(verbatim: row.displayPath)
                .lineLimit(1)
                .truncationMode(.head)
                .help(Text(verbatim: row.displayPath))
            Spacer()
            Text(verbatim: row.statusLabel)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
