import SwiftUI

/// One 48 pt recent project (Floating Glass spec §2): the project's rail avatar (28 pt, radius 7, initials 12), the
/// name (13 semibold) and the path (11, `SecondaryLabel`, middle-truncated); trailing, the branch (10.5
/// `SecondaryLabel`
/// after `arrow.triangle.branch`, tail-truncated; round 3) when it is known. A missing folder is not a button: its
/// avatar is dimmed and carries a warning badge, its name is `SecondaryLabel` at full opacity (readable, as the project
/// switcher's row), and "Folder not found" (`SunText`, full strength) replaces the path line.
struct RecentProjectRowView: View {
    let item: RecentProjectItem
    /// The trailing branch line (`RecentBranchesViewModel`), or `nil` for none.
    var branch: RecentBranch?
    let onOpen: () -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        Group {
            if item.isAvailable {
                Button(action: onOpen) {
                    content
                }
                .buttonStyle(.plain)
                .keyboardStopAccessibility(action: onOpen)
            } else {
                content
                    .accessibilityElement(children: .combine)
            }
        }
        .help(Text(verbatim: item.displayPath))
    }

    private var content: some View {
        HStack(spacing: scale.length(Layout.recentRowAvatarGap)) {
            avatar
            VStack(alignment: .leading, spacing: scale.length(Layout.recentRowLineGap)) {
                Text(verbatim: item.name)
                    .uiFont(Typography.recentName)
                    .foregroundStyle(item.isAvailable ? palette.label : palette.secondaryLabel)
                    .lineLimit(1)
                detail
            }
            Spacer(minLength: 0)
            if let branch, item.isAvailable {
                branchLine(branch)
            }
        }
        .padding(.horizontal, scale.length(Layout.recentRowPadding))
        .frame(maxWidth: .infinity, minHeight: scale.length(Layout.recentRowHeight), alignment: .leading)
        .contentShape(Rectangle())
    }

    @ViewBuilder private var detail: some View {
        if item.isAvailable {
            Text(verbatim: item.displayPath)
                .uiFont(Typography.recentPath)
                .foregroundStyle(palette.secondaryLabel)
                .lineLimit(1)
                .truncationMode(.middle)
        } else {
            Text("recents.missing")
                .uiFont(Typography.recentPath)
                .foregroundStyle(palette.sunText)
                .lineLimit(1)
        }
    }

    private func branchLine(_ branch: RecentBranch) -> some View {
        HStack(spacing: scale.length(Layout.recentBranchGap)) {
            Image(systemName: SymbolName.branch)
                .accessibilityHidden(true)
            Text(verbatim: branch.label)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .uiFont(Typography.recentBranch)
        .foregroundStyle(palette.secondaryLabel)
        .frame(maxWidth: scale.length(Layout.recentBranchMaxWidth), alignment: .trailing)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.leading, scale.length(Layout.recentBranchGap))
    }

    private var avatar: some View {
        ProjectRailAvatarView(
            initials: item.initials,
            avatar: item.avatar,
            size: scale.length(Layout.recentAvatarSize),
            projectURL: item.url,
            cornerRadius: Layout.Radius.smallAvatar,
            initialsFont: Typography.recentInitials
        )
        .opacity(item.isAvailable ? Layout.fullOpacity : Layout.missingProjectOpacity)
        .overlay(alignment: .bottomTrailing) {
            if !item.isAvailable {
                missingBadge
                    .offset(
                        x: scale.length(Layout.recentMissingBadgeOverhang),
                        y: scale.length(Layout.recentMissingBadgeOverhang)
                    )
            }
        }
    }

    /// The warning badge on a missing folder's avatar (`SunText` glyph on a content-coloured disc).
    private var missingBadge: some View {
        Image(systemName: SymbolName.missingMarker)
            .uiFont(Typography.missingBadge)
            .foregroundStyle(palette.sunText)
            .frame(width: scale.length(Layout.missingBadgeSize), height: scale.length(Layout.missingBadgeSize))
            .background(palette.contentBackground, in: Circle())
            .accessibilityHidden(true)
    }
}
