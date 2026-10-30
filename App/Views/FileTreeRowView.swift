import SwiftUI

/// One row of the file tree (24 pt at the Medium sidebar text size, `SidebarTypography`): 1 pt indent guides under each
/// ancestor's chevron, 16 pt indent per level, a
/// 12 pt secondary chevron for expandable folders, the 16 pt real icon (the system folder icon for folders, the
/// type icon for files) and the name (primary). On a selected row the chevron and the name turn white.
struct FileTreeRowView: View {
    let row: FileTreeRow
    let icons: FileIconStore
    let onToggle: () -> Void
    @Environment(\.palette) private var palette
    @Environment(\.sidebarTypography) private var typography

    @Environment(\.backgroundProminence) private var backgroundProminence

    var body: some View {
        HStack(spacing: Layout.spacingXSmall) {
            disclosure
                .frame(width: Layout.treeDisclosureWidth)
            HStack(spacing: Layout.rowInnerSpacing) {
                FileIconView(source: iconSource, size: Layout.mediumIconSize, store: icons, isOnSelection: isSelected)
                Text(verbatim: row.node.name)
                    .font(typography.body)
                    .foregroundStyle(isSelected ? palette.onSelection : palette.label)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
        .help(Text(verbatim: row.node.name))
        .padding(.leading, CGFloat(row.depth) * Layout.treeIndentPerLevel)
        .frame(minHeight: typography.treeRowHeight)
        .background(alignment: .leading) {
            if !isSelected {
                TreeIndentGuidesView(depth: row.depth)
            }
        }
    }

    @ViewBuilder private var disclosure: some View {
        if row.node.isExpandable {
            Button(action: onToggle) {
                Image(systemName: row.isExpanded ? SymbolName.expanded : SymbolName.collapsed)
                    .font(Typography.disclosureChevron)
                    .foregroundStyle(isSelected ? palette.onSelection : palette.secondaryLabel)
                    .frame(width: Layout.treeDisclosureWidth, height: typography.treeRowHeight)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(disclosureLabel)
        } else {
            palette.clear
        }
    }

    private var isSelected: Bool {
        backgroundProminence == .increased
    }

    private var iconSource: FileIconSource {
        .treeItem(
            url: row.node.url,
            isDirectory: row.node.isDirectory,
            isPackage: row.node.isPackage,
            isSymlink: row.node.isSymlink
        )
    }

    private var disclosureLabel: Text {
        if row.isExpanded {
            return Text("tree.collapse", tableName: "Workspace")
        }
        return Text("tree.expand", tableName: "Workspace")
    }
}
