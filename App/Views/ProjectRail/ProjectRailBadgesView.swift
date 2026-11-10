import SwiftUI

/// A tile's status badges over its avatar (project rail spec §1), told apart by position, size and glyph: Claude
/// running top-right (14 pt `ClaudeBadge` disc with a white sparkle), terminal running bottom-right (9 pt
/// `RunningIndicator` dot), uncommitted changes bottom-left (8 pt `RailDirty` dot), a terminal bell not looked at yet
/// top-left (8 pt accent dot, the colour of the tab's bell mark; brief 42c). Only the discs: their 2 pt rings
/// are holes in the avatar (`ProjectRailAvatarView.cutouts`). Not accessibility elements: the tile's value says the
/// same.
struct ProjectRailBadgesView: View {
    let item: ProjectRailItem
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        let side = scale.length(Layout.projectRailAvatarSize)
        ZStack(alignment: .topLeading) {
            ForEach(ProjectRailBadge.badges(for: item), id: \.self) { badge in
                disc(badge)
                    .position(badge.centre(inAvatarOf: side, scale: scale))
            }
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }

    private func disc(_ badge: ProjectRailBadge) -> some View {
        Circle()
            .fill(fill(badge.kind))
            .frame(width: badge.diameter(at: scale), height: badge.diameter(at: scale))
            .overlay {
                if badge.kind == .claude {
                    Image(systemName: SymbolName.claudeSparkle)
                        .uiFont(Typography.railClaudeGlyph)
                        .foregroundStyle(palette.onSelection) // White in every theme: the disc carries the contrast.
                }
            }
    }

    private func fill(_ kind: ProjectRailBadge.Kind) -> Color {
        switch kind {
        case .claude:
            palette.claudeBadge
        case .terminal:
            palette.runningIndicator
        case .dirty:
            palette.railDirty
        case .bell:
            palette.accentText
        }
    }
}
