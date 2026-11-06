import SwiftUI

/// A tile's hover popover (project rail spec §3, render 04): avatar, name and `~`-abbreviated path; the branch; one
/// line per status ("12 uncommitted changes", "Terminal running" / "No terminal running", "Claude running"); then
/// "Click to switch" (or "Current project") with the ⌥⌘N key caps from the current keymap (`\.keymap`).
struct ProjectRailPopoverView: View {
    private static let table = "ProjectRail"

    let item: ProjectRailItem
    let isCurrent: Bool
    /// The ⌥⌘ slot that reaches this project, if any.
    let shortcutSlot: Int?
    @Environment(\.palette) private var palette
    @Environment(\.keymap) private var keymap

    var body: some View {
        VStack(alignment: .leading, spacing: Layout.projectRailPopoverSpacing) {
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
        .padding(Layout.projectRailPopoverPadding)
        .frame(width: Layout.projectRailPopoverWidth, alignment: .leading)
    }

    private var header: some View {
        HStack(spacing: Layout.projectRailPopoverSpacing) {
            ProjectRailAvatarView(
                initials: item.initials, avatar: item.avatar, size: Layout.projectRailPopoverAvatarSize
            )
            VStack(alignment: .leading) {
                Text(verbatim: item.name)
                    .font(Typography.railPopoverName)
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
            line(glyph: Image(systemName: SymbolName.railTerminal), text: status.text, tint: palette.runningIndicator)
        case .noTerminal:
            line(glyph: Image(systemName: SymbolName.railTerminal), text: status.text)
        case .claudeRunning:
            line(glyph: Image(systemName: SymbolName.claudeSparkle), text: status.text, tint: palette.claudeBadge)
        }
    }

    private func line(
        glyph: Image,
        text: String,
        tint: Color? = nil,
        glyphFont: Font = Typography.railPopoverGlyph
    ) -> some View {
        HStack(spacing: Layout.projectRailPopoverSpacing) {
            glyph
                .font(glyphFont)
                .foregroundStyle(tint ?? palette.secondaryLabel)
                .frame(width: Layout.projectRailPopoverGlyphBox)
                .accessibilityHidden(true)
            Text(verbatim: text)
                .font(Typography.railPopoverLine)
                .foregroundStyle(palette.label)
                .lineLimit(1)
        }
    }

    private var footer: some View {
        HStack(alignment: .firstTextBaseline, spacing: Layout.projectRailKeyCapSpacing) {
            Text(hintKey, tableName: Self.table)
                .font(Typography.railPopoverHint)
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
