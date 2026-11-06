import SwiftUI

/// One 44 pt row of the project quick switcher (project switcher spec §2): the project's avatar (28, radius 7), its
/// name
/// (13 medium; semibold with the "current" tag for the current project) over the `~`-path and, for an open project, the
/// branch; trailing the rail's status glyphs and the ⌥⌘N text. A missing folder looks as in `RecentProjectRowView`:
/// dimmed avatar and name, warning badge, "Folder not found" in `SunText`. On the selected plate every foreground is
/// `OnSelection` and only the avatar stays dimmed. Matched characters are bold, as in Quick Open.
struct ProjectSwitcherRowView: View {
    let row: ProjectSwitcherRow
    let isSelected: Bool
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.keymap) private var keymap

    var body: some View {
        HStack(spacing: scale.length(Layout.recentRowAvatarGap)) {
            avatar
            VStack(alignment: .leading, spacing: scale.length(Layout.recentRowLineGap)) {
                nameLine
                detailLine
            }
            Spacer(minLength: 0)
            trailing
        }
        .padding(.horizontal, scale.length(Layout.popupRowContentInset))
        .frame(height: scale.length(Layout.projectSwitcherRowHeight))
        .background {
            PopupSelectionPlate(isSelected: isSelected)
        }
        .contentShape(Rectangle())
        .help(Text(verbatim: row.path))
    }

    private var isMissing: Bool {
        row.kind == .missing
    }

    private var secondary: Color {
        isSelected ? palette.onSelection : palette.secondaryLabel
    }

    private var avatar: some View {
        ProjectRailAvatarView(
            initials: row.initials,
            avatar: row.avatar,
            size: scale.length(Layout.recentAvatarSize),
            cornerRadius: Layout.Radius.smallAvatar,
            initialsFont: Typography.recentInitials
        )
        .opacity(isMissing ? Layout.missingProjectOpacity : Layout.fullOpacity)
        .overlay(alignment: .bottomTrailing) {
            if isMissing {
                ProjectSwitcherMissingBadge(isSelected: isSelected)
            }
        }
    }

    private var nameLine: some View {
        HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.rowInnerSpacing)) {
            highlighted(
                row.name, ranges: row.nameHighlights,
                font: row.kind == .current ? Typography.railRowNameCurrent : Typography.railRowName,
                color: isSelected ? palette.onSelection : palette.label
            )
            .truncationMode(.tail)
            .opacity(isMissing && !isSelected ? Layout.missingProjectOpacity : Layout.fullOpacity)
            if row.kind == .current {
                Text("projectSwitcher.row.current")
                    .uiFont(Typography.railRowDetail)
                    .foregroundStyle(secondary)
                    .lineLimit(1)
                    .fixedSize()
            }
        }
    }

    @ViewBuilder private var detailLine: some View {
        if isMissing {
            Text("recents.missing")
                .uiFont(Typography.railRowDetail)
                .foregroundStyle(isSelected ? palette.onSelection : palette.sunText)
                .lineLimit(1)
        } else {
            HStack(spacing: 0) {
                highlighted(row.path, ranges: row.pathHighlights, font: Typography.railRowDetail, color: secondary)
                    .truncationMode(.middle)
                if let branch = row.openItem?.branch {
                    branchText(branch)
                }
            }
        }
    }

    /// " · main", the branch tail-truncated at its share of the line.
    private func branchText(_ branch: String) -> some View {
        HStack(spacing: scale.length(Layout.recentBranchGap)) {
            Text("projectRail.row.separator", tableName: "ProjectRail")
                .fixedSize()
            Text(verbatim: branch)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: scale.length(Layout.recentBranchMaxWidth), alignment: .leading)
                .fixedSize()
        }
        .uiFont(Typography.railRowDetail)
        .foregroundStyle(secondary)
    }

    private var trailing: some View {
        HStack(spacing: scale.length(Layout.spacingMedium)) {
            if let item = row.openItem {
                ProjectRailRowGlyphs(item: item, onSelection: isSelected)
                    .padding(.leading, scale.length(Layout.projectRailRowGlyphsGap))
            }
            if let shortcut = shortcutText {
                Text(verbatim: shortcut)
                    .uiFont(Typography.callout)
                    .foregroundStyle(secondary)
                    .lineLimit(1)
                    .fixedSize()
            }
        }
    }

    /// The ⌥⌘N text of the row's slot, from the current keymap; `nil` when it has no key.
    private var shortcutText: String? {
        row.shortcutSlot
            .flatMap(ShortcutAction.goToProject(slot:))
            .flatMap { keymap.shortcut(for: $0) }?
            .displayText()
    }

    private func highlighted(_ text: String, ranges: [Range<Int>], font: FontToken, color: Color) -> some View {
        var highlight = AttributeContainer()
        highlight.font = scale.font(font).bold()
        highlight.foregroundColor = isSelected ? palette.onSelection : palette.accentText
        return Text(HighlightedText.attributed(text, utf16Ranges: ranges, highlight: highlight))
            .uiFont(font)
            .foregroundStyle(color)
            .lineLimit(1)
    }
}
