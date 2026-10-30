import SwiftUI

/// One 52 pt recent project: the real 32 pt folder icon, the name (headline) and the path (SF Mono, secondary).
/// A missing folder is not a button: its icon and name are dimmed, the icon carries a warning badge, and
/// "Folder not found" (SunText, full strength) replaces the path line. The highlighted row (decided by
/// `RecentRowHighlight`) shows a trailing secondary chevron, hidden from accessibility.
struct RecentProjectRowView: View {
    let item: RecentProjectItem
    let icons: FileIconStore
    let isHighlighted: Bool
    let onOpen: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        Group {
            if item.isAvailable {
                Button(action: onOpen) {
                    content
                }
                .buttonStyle(.plain)
            } else {
                content
                    .accessibilityElement(children: .combine)
            }
        }
        .help(Text(verbatim: item.displayPath))
    }

    private var content: some View {
        HStack(spacing: Layout.spacingMedium) {
            icon
            VStack(alignment: .leading, spacing: Layout.spacingXXSmall) {
                Text(verbatim: item.name)
                    .font(Typography.headline)
                    .foregroundStyle(palette.label)
                    .lineLimit(1)
                    .opacity(item.isAvailable ? Layout.fullOpacity : Layout.missingProjectOpacity)
                detail
            }
            Spacer(minLength: Layout.spacingMedium)
            if isHighlighted {
                Image(systemName: SymbolName.recentRowChevron)
                    .font(Typography.recentChevron)
                    .foregroundStyle(palette.secondaryLabel)
                    .padding(.trailing, Layout.spacingMedium)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: Layout.recentRowHeight, alignment: .leading)
        .contentShape(Rectangle())
    }

    @ViewBuilder private var detail: some View {
        if item.isAvailable {
            Text(verbatim: item.displayPath)
                .font(Typography.monoSmall)
                .foregroundStyle(palette.secondaryLabel)
                .lineLimit(1)
                .truncationMode(.middle)
        } else {
            Text("recents.missing")
                .font(Typography.callout)
                .foregroundStyle(palette.sunText)
                .lineLimit(1)
        }
    }

    private var icon: some View {
        FileIconView(source: .icon(.folder), size: Layout.recentIconSize, store: icons)
            .opacity(item.isAvailable ? Layout.fullOpacity : Layout.missingProjectOpacity)
            .overlay(alignment: .bottomTrailing) {
                if !item.isAvailable {
                    missingBadge
                }
            }
    }

    /// The warning badge on a missing folder's icon (SunText glyph on a content-coloured disc).
    private var missingBadge: some View {
        Image(systemName: SymbolName.missingMarker)
            .font(Typography.missingBadge)
            .foregroundStyle(palette.sunText)
            .frame(width: Layout.missingBadgeSize, height: Layout.missingBadgeSize)
            .background(palette.contentBackground, in: Circle())
            .accessibilityHidden(true)
    }
}
