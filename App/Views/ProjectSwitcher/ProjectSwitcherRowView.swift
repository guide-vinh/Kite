import SwiftUI

/// One 44 pt row of the project quick switcher (project switcher spec §2): the project's avatar (28, radius 7), its
/// name (13 medium; semibold with the "current" tag for the current project) over the `~`-path and, for an open
/// project, " · " and the branch (the separator string's own spaces are the whole gap); trailing the rail's status
/// glyphs and the ⌥⌘N text. A missing folder: the avatar dimmed with the warning badge, the name in `SecondaryLabel`
/// at full opacity, "Folder not found" in `SunText`. On the selected plate every foreground is `OnSelection`, the
/// avatar gets a 1 pt `OnSelection` ring (one avatar fill per theme vanishes on `SelectionFill` without it) and only a
/// missing avatar stays dimmed. Matched characters are bold, as in Quick Open.
struct ProjectSwitcherRowView: View {
    let row: ProjectSwitcherRow
    let isSelected: Bool
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.keymap) private var keymap
    @Environment(\.locale) private var locale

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
            projectURL: row.url,
            cornerRadius: Layout.Radius.smallAvatar,
            initialsFont: Typography.recentInitials
        )
        .opacity(isMissing ? Layout.missingProjectOpacity : Layout.fullOpacity)
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: Layout.Radius.smallAvatar, style: .continuous)
                    .strokeBorder(palette.onSelection, lineWidth: Layout.panelStrokeWidth)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if isMissing {
                ProjectSwitcherMissingBadge(isSelected: isSelected)
                    .offset(
                        x: scale.length(Layout.recentMissingBadgeOverhang),
                        y: scale.length(Layout.recentMissingBadgeOverhang)
                    )
            }
        }
    }

    /// The name's colour: `Label`, or `SecondaryLabel` for a missing folder (readable, still inactive: spec §2);
    /// `OnSelection` on the plate.
    private var nameColor: Color {
        if isSelected {
            return palette.onSelection
        }
        return isMissing ? palette.secondaryLabel : palette.label
    }

    private var nameLine: some View {
        HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.rowInnerSpacing)) {
            highlighted(
                row.name, ranges: row.nameHighlights,
                font: row.kind == .current ? Typography.railRowNameCurrent : Typography.railRowName,
                color: nameColor
            )
            .truncationMode(.tail)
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
                if let branch = row.openItem?.branch(bundle: bundle, locale: locale) {
                    branchText(branch)
                }
            }
        }
    }

    /// The string tables of the view's language (`\.locale`).
    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    /// " · main": the separator string (its own spaces are the gap on each side of the dot, tokens.md), then the
    /// branch tail-truncated at its share of the line.
    private func branchText(_ branch: String) -> some View {
        HStack(spacing: 0) {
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
