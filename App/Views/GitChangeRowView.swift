import SwiftUI

/// One changed file (28 pt), as the Kite Sky design: the leading coloured status badge, the file type's real icon,
/// the file name (primary; renames "old → new") and the folder (secondary, head-truncated). The name tail-truncates;
/// the full path is the tooltip. VoiceOver still reads name, folder, then status (the badge sorts last).
struct GitChangeRowView: View {
    let row: GitChangeRow
    let icons: FileIconStore
    @Environment(\.palette) private var palette

    @Environment(\.backgroundProminence) private var backgroundProminence

    var body: some View {
        HStack(spacing: Layout.rowInnerSpacing) {
            StatusBadgeView(status: row.status)
                .accessibilitySortPriority(Layout.trailingAccessibilitySortPriority)
            FileIconView(
                source: .icon(FileIconSource.fileType(ofName: row.path)),
                size: Layout.mediumIconSize,
                store: icons,
                isOnSelection: isSelected
            )
            Text(verbatim: row.fileName)
                .font(Typography.body)
                .foregroundStyle(isSelected ? palette.onSelection : palette.label)
                .lineLimit(1)
                .truncationMode(.tail)
                .layoutPriority(1)
            if !row.directory.isEmpty {
                Text(verbatim: row.directory)
                    .font(Typography.callout)
                    .foregroundStyle(isSelected ? palette.onSelection : palette.secondaryLabel)
                    .lineLimit(1)
                    .truncationMode(.head)
            }
            Spacer(minLength: Layout.spacingXSmall)
            if row.isSubmodule {
                Text("git.change.submodule", tableName: "Workspace")
                    .font(Typography.badgeLetter)
                    .foregroundStyle(isSelected ? palette.onSelection : palette.secondaryLabel)
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .frame(minHeight: Layout.changeRowHeight)
        .help(Text(verbatim: row.displayPath))
        .accessibilityElement(children: .combine)
    }

    private var isSelected: Bool {
        backgroundProminence == .increased
    }
}
