import SwiftUI

/// An expanded row's trailing status glyphs (spec §1, render 03), 13 pt and 6 pt apart, in this order: the dirty dot
/// (`RailDirty`), the terminal (`RunningIndicator`), the Claude sparkle (`ClaudeBadge`), the terminal bell not looked
/// at yet (`AccentText`, the tab's bell mark; the collapsed tile's top-left badge, brief 42 Peer 4); only the ones that
/// apply (`ProjectRailGlyph`). Each has a tooltip saying what it means. Not accessibility elements: the row's value
/// says the same. `onSelection` paints them all `OnSelection` for a selected plate (project switcher spec §2: the
/// status colours fall under 3:1 there; they are told apart by shape).
struct ProjectRailRowGlyphs: View {
    let item: ProjectRailItem
    var onSelection = false
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: scale.length(Layout.projectRailRowGlyphSpacing)) {
            ForEach(ProjectRailGlyph.glyphs(for: item), id: \.self) { kind in
                glyph(kind)
                    .help(Text(verbatim: kind.help(
                        for: item, bundle: LocalizedBundle.bundle(for: locale), locale: locale
                    )))
            }
        }
        .fixedSize()
        .accessibilityHidden(true)
    }

    @ViewBuilder private func glyph(_ kind: ProjectRailGlyph) -> some View {
        switch kind {
        case .dirty:
            Circle()
                .fill(onSelection ? palette.onSelection : palette.railDirty)
                .frame(
                    width: scale.length(Layout.projectRailRowDirtyDotSize),
                    height: scale.length(Layout.projectRailRowDirtyDotSize)
                )
        case .terminal:
            symbol(SymbolName.railTerminal, tint: onSelection ? palette.onSelection : palette.runningIndicator)
        case .claude:
            symbol(SymbolName.claudeSparkle, tint: onSelection ? palette.onSelection : palette.claudeBadge)
        case .bell:
            symbol(SymbolName.terminalBell, tint: onSelection ? palette.onSelection : palette.accentText)
        }
    }

    private func symbol(_ name: String, tint: Color) -> some View {
        Image(systemName: name)
            .resizable()
            .scaledToFit()
            .foregroundStyle(tint)
            .frame(
                width: scale.length(Layout.projectRailRowGlyphSize),
                height: scale.length(Layout.projectRailRowGlyphSize)
            )
    }
}
