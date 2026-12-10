import SwiftUI

/// One conflicting file (git spec §3): 24 pt, the status letter, the file's glyph, its name and folder.
struct BranchConflictRowView: View {
    let row: BranchConflictRow
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: scale.length(Layout.rowInnerSpacing)) {
            if let status = row.status {
                Text(verbatim: status.badgeLetter)
                    .uiFont(Typography.statusLetter)
                    .foregroundStyle(palette.statusBadgeText(status))
                    .frame(width: scale.length(Layout.branchConflictLetterWidth))
            } else {
                Color.clear
                    .frame(width: scale.length(Layout.branchConflictLetterWidth))
            }
            FileSymbolView(
                symbol: .file(named: row.symbolName),
                pointSize: scale.length(Layout.fileSymbolPointSize),
                frameSize: scale.length(Layout.mediumIconSize),
                isOnSelection: false
            )
            Text(verbatim: row.fileName)
                .uiFont(Typography.popupRowTitle)
                .foregroundStyle(palette.label)
                .lineLimit(1)
                .layoutPriority(1)
            if !row.directory.isEmpty {
                Text(verbatim: row.directory)
                    .uiFont(Typography.branchRowDetail)
                    .foregroundStyle(palette.secondaryLabel)
                    .lineLimit(1)
                    .truncationMode(.head)
            }
            Spacer(minLength: 0)
        }
        .frame(height: scale.length(Layout.branchConflictRowHeight))
        .help(Text(verbatim: row.path))
        .accessibilityElement(children: .combine)
    }
}
