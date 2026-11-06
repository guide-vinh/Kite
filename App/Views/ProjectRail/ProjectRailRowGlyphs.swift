import SwiftUI

/// An expanded row's trailing status glyphs (spec §1, render 03), 13 pt and 6 pt apart, in this order: the dirty dot
/// (`RailDirty`), the terminal (`RunningIndicator`), the Claude sparkle (`ClaudeBadge`); only the ones that apply. Not
/// accessibility elements: the row's value says the same. `onSelection` paints all three `OnSelection` for a selected
/// plate (project switcher spec §2: the status colours fall under 3:1 there; they are told apart by shape).
struct ProjectRailRowGlyphs: View {
    let item: ProjectRailItem
    var onSelection = false
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: scale.length(Layout.projectRailRowGlyphSpacing)) {
            if item.isDirty {
                Circle()
                    .fill(onSelection ? palette.onSelection : palette.railDirty)
                    .frame(
                        width: scale.length(Layout.projectRailRowDirtyDotSize),
                        height: scale.length(Layout.projectRailRowDirtyDotSize)
                    )
            }
            if item.isTerminalRunning {
                glyph(SymbolName.railTerminal, tint: onSelection ? palette.onSelection : palette.runningIndicator)
            }
            if item.claude == .running {
                glyph(SymbolName.claudeSparkle, tint: onSelection ? palette.onSelection : palette.claudeBadge)
            }
        }
        .fixedSize()
        .accessibilityHidden(true)
    }

    private func glyph(_ name: String, tint: Color) -> some View {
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
