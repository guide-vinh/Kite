import SwiftUI

/// The coordinator tile's glyph with its state (HUBINTRO, `CoordinatorTileState`), the marks of the terminal pills:
/// in `SecondaryLabel` while the coordinator does not run; in the agent's colour (`Palette.agentMark`) while it runs;
/// with the quiet "working" ring (`TerminalPillWorkingRing`) while it works; with an `AccentText` dot (the pills'
/// "needs you" colour) on its top-trailing corner while it needs the user. Decorative: the tile's value says it. Not
/// dimmed here: the collapsed button dims its label, the expanded row its glyph.
struct ProjectRailCoordinatorGlyph: View {
    let state: CoordinatorTileState
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        Image(systemName: SymbolName.railCoordinator)
            .uiFont(Typography.railFooterGlyph)
            .foregroundStyle(state.isRunning ? palette.agentMark(.claude) : palette.secondaryLabel)
            .overlay {
                if let working = state.working {
                    TerminalPillWorkingRing(progress: working.progress, size: Layout.projectRailCoordinatorRingSize)
                }
            }
            .overlay(alignment: .topTrailing) {
                if state == .needsYou {
                    let offset = scale.length(Layout.projectRailCoordinatorAttentionDotOffset)
                    Circle()
                        .fill(palette.accentText)
                        .frame(
                            width: scale.length(Layout.projectRailCoordinatorAttentionDotSize),
                            height: scale.length(Layout.projectRailCoordinatorAttentionDotSize)
                        )
                        .offset(x: offset, y: -offset)
                }
            }
            .accessibilityHidden(true)
    }
}
