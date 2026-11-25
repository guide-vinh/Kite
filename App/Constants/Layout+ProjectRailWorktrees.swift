import SwiftUI

/// The rail's worktree marks (G5-C phase 1): variant A's branch badge and row glyph, variant B's child tiles and rows.
extension Layout {
    /// The branch disc at the bottom centre of a worktree's avatar (between the dirty and terminal dots).
    static let projectRailWorktreeBadgeSize: ScalableLength = 11
    /// The branch glyph's point size in that disc.
    static let projectRailWorktreeGlyphSize: ScalableLength = 7
    /// A child tile's avatar and badges, drawn at this fraction of a tile's (variant B, collapsed).
    static let projectRailChildScale: CGFloat = 0.75
    /// The line joining a child tile to the tile above it (variant B, collapsed).
    static let projectRailChildConnectorWidth: CGFloat = 2
    /// How far a child row is indented past a row's avatar inset (variant B, expanded).
    static let projectRailChildRowIndent: ScalableLength = 14
    /// The branch glyph's box in a child row, in place of the avatar (variant B, expanded).
    static let projectRailChildRowGlyphBox: ScalableLength = 20
}
