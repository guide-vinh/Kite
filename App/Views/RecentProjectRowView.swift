import SwiftUI

/// One 48 pt recent project (Floating Glass spec §2): the project's rail avatar (28 pt, radius 7, initials 12), the
/// name (13 semibold) and the path (11, `SecondaryLabel`, middle-truncated). A missing folder is not a button: its
/// avatar and name are dimmed, the avatar carries a warning badge, and "Folder not found" (`SunText`, full strength)
/// replaces the path line.
struct RecentProjectRowView: View {
    let item: RecentProjectItem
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
        HStack(spacing: Layout.recentRowAvatarGap) {
            avatar
            VStack(alignment: .leading, spacing: Layout.recentRowLineGap) {
                Text(verbatim: item.name)
                    .font(Typography.recentName)
                    .foregroundStyle(palette.label)
                    .lineLimit(1)
                    .opacity(item.isAvailable ? Layout.fullOpacity : Layout.missingProjectOpacity)
                detail
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Layout.recentRowPadding)
        .frame(maxWidth: .infinity, minHeight: Layout.recentRowHeight, alignment: .leading)
        .contentShape(Rectangle())
    }

    @ViewBuilder private var detail: some View {
        if item.isAvailable {
            Text(verbatim: item.displayPath)
                .font(Typography.recentPath)
                .foregroundStyle(palette.secondaryLabel)
                .lineLimit(1)
                .truncationMode(.middle)
        } else {
            Text("recents.missing")
                .font(Typography.recentPath)
                .foregroundStyle(palette.sunText)
                .lineLimit(1)
        }
    }

    private var avatar: some View {
        ProjectRailAvatarView(
            initials: item.initials,
            avatar: item.avatar,
            size: Layout.recentAvatarSize,
            cornerRadius: Layout.Radius.smallAvatar,
            initialsFont: Typography.recentInitials
        )
        .opacity(item.isAvailable ? Layout.fullOpacity : Layout.missingProjectOpacity)
        .overlay(alignment: .bottomTrailing) {
            if !item.isAvailable {
                missingBadge
            }
        }
    }

    /// The warning badge on a missing folder's avatar (`SunText` glyph on a content-coloured disc).
    private var missingBadge: some View {
        Image(systemName: SymbolName.missingMarker)
            .font(Typography.missingBadge)
            .foregroundStyle(palette.sunText)
            .frame(width: Layout.missingBadgeSize, height: Layout.missingBadgeSize)
            .background(palette.contentBackground, in: Circle())
            .accessibilityHidden(true)
    }
}
