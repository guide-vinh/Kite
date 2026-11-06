import Foundation
import SwiftUI

/// One changed file (28 pt at the Medium sidebar text size, `SidebarTypography`): the leading coloured status letter
/// (`StatusBadgeView`), the file type's SF Symbol (`FileTypeSymbol`),
/// the file name (primary; renames "old → new") and the folder (secondary, head-truncated). The name tail-truncates;
/// the full path is the tooltip. VoiceOver still reads name, folder, then status (the badge sorts last).
struct GitChangeRowView: View {
    let row: GitChangeRow
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.sidebarTypography) private var typography

    @Environment(\.backgroundProminence) private var backgroundProminence

    var body: some View {
        HStack(spacing: scale.length(Layout.rowInnerSpacing)) {
            StatusBadgeView(status: row.status)
                .accessibilitySortPriority(Layout.trailingAccessibilitySortPriority)
            FileSymbolView(
                symbol: .file(named: (row.path as NSString).lastPathComponent),
                pointSize: scale.length(Layout.fileSymbolPointSize),
                frameSize: scale.length(Layout.mediumIconSize),
                isOnSelection: isSelected
            )
            Text(verbatim: row.fileName)
                .font(typography.body)
                .foregroundStyle(isSelected ? palette.onSelection : palette.label)
                .lineLimit(1)
                .truncationMode(.tail)
                .layoutPriority(1)
            if !row.directory.isEmpty {
                Text(verbatim: row.directory)
                    .font(typography.secondary)
                    .foregroundStyle(isSelected ? palette.onSelection : palette.secondaryLabel)
                    .lineLimit(1)
                    .truncationMode(.head)
            }
            Spacer(minLength: scale.length(Layout.spacingXSmall))
            if row.isSubmodule {
                Text("git.change.submodule", tableName: "Workspace")
                    .uiFont(Typography.badgeLetter)
                    .foregroundStyle(isSelected ? palette.onSelection : palette.secondaryLabel)
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .frame(minHeight: typography.changeRowHeight)
        .help(Text(verbatim: row.displayPath))
        .accessibilityElement(children: .combine)
    }

    private var isSelected: Bool {
        backgroundProminence == .increased
    }
}
