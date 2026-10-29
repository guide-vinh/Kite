import SwiftUI

/// One row of the file tree: indent, disclosure chevron (expandable folders), icon and name.
struct FileTreeRowView: View {
    let row: FileTreeRow
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: Layout.treeRowSpacing) {
            disclosure
                .frame(width: Layout.treeDisclosureWidth)
            Image(systemName: iconName)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(verbatim: row.node.name)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(.leading, CGFloat(row.depth) * Layout.treeIndentPerLevel)
    }

    @ViewBuilder private var disclosure: some View {
        if row.node.isExpandable {
            Button(action: onToggle) {
                Image(systemName: row.isExpanded ? SymbolName.expanded : SymbolName.collapsed)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(disclosureLabel)
        } else {
            Color.clear
        }
    }

    private var disclosureLabel: Text {
        if row.isExpanded {
            return Text("tree.collapse", tableName: "Workspace")
        }
        return Text("tree.expand", tableName: "Workspace")
    }

    private var iconName: String {
        if row.node.isSymlink {
            return SymbolName.symlink
        }
        if row.node.isPackage {
            return SymbolName.package
        }
        return row.node.isDirectory ? SymbolName.folder : SymbolName.file
    }
}
