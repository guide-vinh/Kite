import SwiftUI

/// One row of the file tree (24 pt at the Medium sidebar text size, `SidebarTypography`): 1 pt indent guides under each
/// ancestor's chevron, 14 pt indent per level (Floating Glass spec §2), a 12 pt secondary chevron for expandable
/// folders, the 15 pt file-type SF Symbol (`FileTypeSymbol`: accent `folder.fill`, code-tinted `swift`, …) and the
/// name (primary); trailing, a changed file's status letter (`StatusBadgeView`, the Changes list's tokens; round 3).
/// On a focused selection the chevron, the symbol, the name and the letter turn white. The name's tooltip shows only
/// while the name is truncated (`ListRowTooltip`, UX1-15).
struct FileTreeRowView: View {
    let row: FileTreeRow
    /// The file's git status letter, or `nil` (folders, unchanged files).
    var status: GitChangeStatus?
    let onToggle: () -> Void
    @State private var isNameTruncated = false
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.sidebarTypography) private var typography

    @Environment(\.backgroundProminence) private var backgroundProminence

    var body: some View {
        HStack(spacing: scale.length(Layout.spacingXSmall)) {
            disclosure
                .frame(width: scale.length(Layout.treeDisclosureWidth))
            HStack(spacing: scale.length(Layout.rowInnerSpacing)) {
                FileSymbolView(
                    symbol: symbol,
                    pointSize: scale.length(Layout.fileSymbolPointSize),
                    frameSize: scale.length(Layout.mediumIconSize),
                    isOnSelection: isSelected
                )
                Text(verbatim: row.node.name)
                    .font(typography.body)
                    .foregroundStyle(isSelected ? palette.onSelection : palette.label)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .readsTruncation(
                        ideal: Text(verbatim: row.node.name).font(typography.body), into: $isNameTruncated
                    )
                Spacer(minLength: scale.length(Layout.spacingXSmall))
                if let status {
                    StatusBadgeView(status: status)
                }
            }
        }
        .help(Text(verbatim: ListRowTooltip.treeRow(name: row.node.name, isNameTruncated: isNameTruncated) ?? ""))
        .padding(.leading, CGFloat(row.depth) * scale.length(Layout.treeIndentPerLevel))
        .frame(minHeight: typography.treeRowHeight)
        // The whole row, not only its glyphs, is the row's to SwiftUI: its first click (UX1-12) and double click.
        .contentShape(Rectangle())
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
                    .uiFont(Typography.disclosureChevron)
                    .foregroundStyle(isSelected ? palette.onSelection : palette.secondaryLabel)
                    .frame(width: scale.length(Layout.treeDisclosureWidth), height: typography.treeRowHeight)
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

    private var symbol: FileTypeSymbol {
        .item(
            named: row.node.name,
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
