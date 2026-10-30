@testable import Kite
import SwiftUI

/// Snapshot-only: a column of tree rows for the folder icon comparison. With `realFolder`, folder rows show that
/// real folder icon instead of the accent `folder` symbol; file rows always show their real icons.
struct FolderIconColumn: View {
    let caption: String
    let rows: [FileTreeRow]
    let store: FileIconStore
    let realFolder: FileIconKey?
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: caption)
                .font(Typography.sectionHeader)
                .foregroundStyle(palette.secondaryLabel)
                .padding(.bottom, Layout.spacingMedium)
            ForEach(rows) { row in
                if let realFolder, row.node.isDirectory {
                    HStack(spacing: Layout.rowInnerSpacing) {
                        FileIconView(source: .icon(realFolder), size: Layout.mediumIconSize, store: store)
                        Text(verbatim: row.node.name)
                            .foregroundStyle(palette.label)
                    }
                    .padding(
                        .leading,
                        CGFloat(row.depth) * Layout.treeIndentPerLevel + Layout.treeDisclosureWidth
                            + Layout.spacingXSmall
                    )
                    .frame(height: Layout.treeRowHeight)
                } else {
                    FileTreeRowView(row: row, icons: store) {}
                }
            }
        }
        .frame(width: 220, alignment: .leading)
    }
}
