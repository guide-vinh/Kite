import SwiftUI

/// A tile's status badges over its avatar (project rail spec §1), told apart by position, size and glyph: Claude
/// running top-right (14 pt `ClaudeBadge` disc with a white sparkle), terminal running bottom-right (9 pt
/// `RunningIndicator` dot), uncommitted changes bottom-left (8 pt `RailDirty` dot). Each has a 2 pt ring in the colour
/// behind it, so it looks cut out of the tile. Not accessibility elements: the tile's value says the same.
struct ProjectRailBadgesView: View {
    let item: ProjectRailItem
    /// The colour behind the badges (rail, hover plate or active plate).
    let ringColor: Color
    @Environment(\.palette) private var palette

    var body: some View {
        ZStack {
            if item.claude == .running {
                badge(size: Layout.projectRailClaudeBadgeSize, fill: palette.claudeBadge, corner: .topTrailing) {
                    Image(systemName: SymbolName.claudeSparkle)
                        .font(Typography.railClaudeGlyph)
                        .foregroundStyle(palette.onSelection)
                }
            }
            if item.isTerminalRunning {
                badge(
                    size: Layout.projectRailTerminalBadgeSize, fill: palette.runningIndicator, corner: .bottomTrailing
                ) { EmptyView() }
            }
            if item.isDirty {
                badge(size: Layout.projectRailDirtyBadgeSize, fill: palette.railDirty, corner: .bottomLeading) {
                    EmptyView()
                }
            }
        }
        .accessibilityHidden(true)
    }

    /// A disc of `size` with its ring, centred `Layout.projectRailBadgeInset` inside the avatar's `corner`.
    private func badge(
        size: CGFloat,
        fill: Color,
        corner: Alignment,
        @ViewBuilder glyph: () -> some View
    ) -> some View {
        let ringSize = size + 2 * Layout.projectRailBadgeRingWidth
        let shift = ringSize / 2 - Layout.projectRailBadgeInset
        return ZStack {
            Circle().fill(ringColor).frame(width: ringSize, height: ringSize)
            Circle().fill(fill).frame(width: size, height: size)
            glyph()
        }
        .frame(width: ringSize, height: ringSize)
        .offset(
            x: corner.horizontal == .leading ? -shift : shift,
            y: corner.vertical == .top ? -shift : shift
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: corner)
    }
}
