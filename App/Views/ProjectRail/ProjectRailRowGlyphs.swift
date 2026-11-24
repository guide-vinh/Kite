import SwiftUI

/// An expanded row's trailing status glyphs (spec §1, render 03), 13 pt and 6 pt apart, in this order: the dirty dot
/// (`RailDirty`, 8 pt), the terminal dot (`RunningIndicator`, 9 pt: the tile's badge, so one state has one symbol in
/// the tile, its hint and this row, UX2-15), the running agent's own glyph (`Palette.agentMark`: Claude Code's sparkle
/// in `ClaudeBadge`, Codex's code glyph, POL2), the
/// terminal bell not looked at yet
/// (`AccentText`, the tab's bell mark; the collapsed tile's top-left badge, brief 42 Peer 4); only the ones that
/// apply (`ProjectRailGlyph`). Each has a tooltip saying what it means. Not accessibility elements: the row's value
/// says the same. `onSelection` paints them all `OnSelection` for a selected plate (project switcher spec §2: the
/// status colours fall under 3:1 there; they are told apart by shape, the two dots by their fixed order).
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

    /// The kind's mark (`ProjectRailGlyph.mark`: the tile's dots, else a symbol) in the kind's colour.
    @ViewBuilder private func glyph(_ kind: ProjectRailGlyph) -> some View {
        switch kind.mark(agent: item.agent) {
        case let .dot(size):
            dot(size, fill: tint(kind), isHollowOnSelection: kind == .terminal)
        case let .symbol(name):
            symbol(name, tint: onSelection ? palette.onSelection : tint(kind))
        }
    }

    private func tint(_ kind: ProjectRailGlyph) -> Color {
        switch kind {
        case .dirty: palette.railDirty
        case .terminal: palette.runningIndicator
        case .claude: palette.agentMark(item.agent ?? .claude)
        case .bell: palette.accentText
        }
    }

    /// A status dot at its own size (as the dirty dot always was, so the row's glyphs take no more width than with the
    /// old 13 pt terminal glyph). On a selected plate both dots are `OnSelection`, so the terminal's is a ring there
    /// (`isHollowOnSelection`) and the two stay told apart by shape.
    private func dot(_ size: ScalableLength, fill: Color, isHollowOnSelection: Bool = false) -> some View {
        Group {
            if onSelection, isHollowOnSelection {
                Circle().strokeBorder(palette.onSelection, lineWidth: Layout.projectRailBadgeRingWidth)
            } else {
                Circle().fill(onSelection ? palette.onSelection : fill)
            }
        }
        .frame(width: scale.length(size), height: scale.length(size))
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
