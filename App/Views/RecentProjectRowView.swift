import SwiftUI

/// One 44 pt recent project: accent `folder` glyph, the name (headline) and the path (SF Mono, secondary). A missing
/// folder is disabled (its text keeps full contrast), with `questionmark.folder` and a trailing red "Folder not found"
/// marker.
struct RecentProjectRowView: View {
    let item: RecentProjectItem
    let onOpen: () -> Void

    var body: some View {
        HStack(spacing: Layout.spacingMedium) {
            Button(action: onOpen) {
                project
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!item.isAvailable)
            if !item.isAvailable {
                missingMarker
            }
        }
        .frame(minHeight: Layout.recentRowHeight)
    }

    private var project: some View {
        HStack(spacing: Layout.spacingMedium) {
            Image(systemName: item.isAvailable ? SymbolName.folder : SymbolName.missingFolder)
                .font(Typography.recentProjectIcon)
                .foregroundStyle(item.isAvailable ? Palette.accent : Palette.secondaryLabel)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Layout.spacingXXSmall) {
                Text(verbatim: item.name)
                    .font(Typography.headline)
                    .foregroundStyle(Palette.label)
                    .lineLimit(1)
                Text(verbatim: item.displayPath)
                    .font(Typography.monoSmall)
                    .foregroundStyle(Palette.secondaryLabel)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .help(Text(verbatim: item.displayPath))
    }

    private var missingMarker: some View {
        Label {
            Text("recents.missing")
        } icon: {
            Image(systemName: SymbolName.missingMarker)
        }
        .font(Typography.callout)
        .foregroundStyle(Palette.systemRed)
        .labelStyle(.titleAndIcon)
        .lineLimit(1)
        .fixedSize()
    }
}
