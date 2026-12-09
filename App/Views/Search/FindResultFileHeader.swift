import SwiftUI

/// A file's header in the Find in Files results: its real icon, name, folder (secondary, head-truncated) and the
/// number of matching lines. VoiceOver reads "<path>, matches: n".
struct FindResultFileHeader: View {
    let group: FindResultGroup
    let icons: FileIconStore
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.sidebarTypography) private var typography
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: scale.length(Layout.rowInnerSpacing)) {
            FileIconView(
                source: .icon(FileIconSource.fileType(ofName: group.name)), size: scale.length(Layout.mediumIconSize),
                store: icons
            )
            Text(verbatim: group.name)
                .font(typography.body.weight(.medium))
                .foregroundStyle(palette.label)
                .lineLimit(1)
                .layoutPriority(1)
            if !group.folder.isEmpty {
                Text(verbatim: group.folder)
                    .font(typography.secondary)
                    .foregroundStyle(palette.secondaryLabel)
                    .lineLimit(1)
                    .truncationMode(.head)
            }
            Spacer(minLength: scale.length(Layout.spacingXSmall))
            Text(verbatim: CountFormatting.text(group.matches.count))
                .uiFont(Typography.sectionCount)
                .foregroundStyle(palette.secondaryLabel)
        }
        .padding(.horizontal, scale.length(Layout.spacingLarge))
        .frame(height: typography.findFileRowHeight)
        .help(Text(verbatim: group.relativePath))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: SearchText.fileLabel(
            path: group.relativePath, count: group.matches.count, bundle: LocalizedBundle.bundle(for: locale),
            locale: locale
        )))
        .accessibilityAddTraits(.isHeader)
    }
}
