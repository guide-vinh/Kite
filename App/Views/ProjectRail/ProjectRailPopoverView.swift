import SwiftUI

/// A tile's hover popover (project rail spec §3, render 04): avatar, name and `~`-abbreviated path; the branch; one
/// line per status ("12 uncommitted changes", "Terminal running" / "No terminal running", "Claude running", "Terminal
/// bell rang"); then
/// "Click to switch" (or "Current project") with the ⌥⌘N key caps from the current keymap (`\.keymap`).
struct ProjectRailPopoverView: View {
    private static let table = "ProjectRail"

    let item: ProjectRailItem
    let isCurrent: Bool
    /// The ⌥⌘ slot that reaches this project, if any.
    let shortcutSlot: Int?
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.keymap) private var keymap

    var body: some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.projectRailPopoverSpacing)) {
            header
            Divider()
            if let branch = item.branch {
                line(glyph: Image(systemName: SymbolName.branch), text: branch)
            }
            ForEach(ProjectRailAccessibility.popoverLines(for: item)) { status in
                line(for: status)
            }
            Divider()
            footer
        }
        .padding(scale.length(Layout.projectRailPopoverPadding))
        .frame(width: scale.length(Layout.projectRailPopoverWidth), alignment: .leading)
    }

    private var header: some View {
        HStack(spacing: scale.length(Layout.projectRailPopoverSpacing)) {
            ProjectRailAvatarView(
                initials: item.initials, avatar: item.avatar, size: scale.length(Layout.projectRailPopoverAvatarSize)
            )
            VStack(alignment: .leading) {
                Text(verbatim: item.name)
                    .uiFont(Typography.railPopoverName)
                    .foregroundStyle(palette.label)
                Text(verbatim: Project(url: item.url).displayPath)
                    .uiFont(Typography.railPopoverPath)
                    .foregroundStyle(palette.secondaryLabel)
                    .truncationMode(.middle)
            }
            .lineLimit(1)
        }
    }

    @ViewBuilder private func line(for status: ProjectRailStatusLine) -> some View {
        switch status.kind {
        case .changes:
            line(
                glyph: Image(systemName: SymbolName.railDirtyDot), text: status.text, tint: palette.railDirty,
                glyphFont: Typography.railPopoverDot
            )
        case .noChanges:
            line(glyph: Image(systemName: SymbolName.clean), text: status.text)
        case .terminalRunning:
            // The tile's green dot (UX2-15: one symbol per state in the tile, the hint and the expanded row).
            line(
                glyph: Image(systemName: SymbolName.railDirtyDot), text: status.text, tint: palette.runningIndicator,
                glyphFont: Typography.railPopoverDot
            )
        case .noTerminal:
            line(glyph: Image(systemName: SymbolName.railTerminal), text: status.text)
        case .claudeRunning:
            line(glyph: Image(systemName: SymbolName.claudeSparkle), text: status.text, tint: palette.claudeBadge)
        case .bellRang:
            line(glyph: Image(systemName: SymbolName.terminalBell), text: status.text, tint: palette.accentText)
        }
    }

    private func line(
        glyph: Image,
        text: String,
        tint: Color? = nil,
        glyphFont: FontToken = Typography.railPopoverGlyph
    ) -> some View {
        HStack(spacing: scale.length(Layout.projectRailPopoverSpacing)) {
            glyph
                .uiFont(glyphFont)
                .foregroundStyle(tint ?? palette.secondaryLabel)
                .frame(width: scale.length(Layout.projectRailPopoverGlyphBox))
                .accessibilityHidden(true)
            Text(verbatim: text)
                .uiFont(Typography.railPopoverLine)
                .foregroundStyle(palette.label)
                .lineLimit(1)
        }
    }

    private var footer: some View {
        HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.projectRailKeyCapSpacing)) {
            Text(hintKey, tableName: Self.table)
                .uiFont(Typography.railPopoverHint)
                .foregroundStyle(palette.secondaryLabel)
            Spacer(minLength: 0)
            ForEach(keyCaps, id: \.self) { cap in
                KeyCapView(text: cap)
            }
        }
    }

    private var hintKey: LocalizedStringKey {
        isCurrent ? "projectRail.popover.current" : "projectRail.popover.clickToSwitch"
    }

    /// The slot's shortcut as separate key caps ("⌥", "⌘", "2"), read from the current keymap; none when unbound.
    private var keyCaps: [String] {
        guard let shortcutSlot, let action = ShortcutAction.goToProject(slot: shortcutSlot) else {
            return []
        }
        return keymap.shortcut(for: action)?.displayText().map(String.init) ?? []
    }
}
