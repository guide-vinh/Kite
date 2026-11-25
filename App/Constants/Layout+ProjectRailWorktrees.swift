import SwiftUI

/// The rail's worktree marks (G5-C): the branch badge and row glyph of a worktree whose main repository is not open,
/// and the child tiles and rows under an open one.
extension Layout {
    /// The branch disc at the bottom centre of a worktree's avatar (between the dirty and terminal dots).
    static let projectRailWorktreeBadgeSize: ScalableLength = 11
    /// The branch glyph's point size in that disc.
    static let projectRailWorktreeGlyphSize: ScalableLength = 7
    /// A child tile's avatar and badges, drawn at this fraction of a tile's (collapsed).
    static let projectRailChildScale: CGFloat = 0.75
    /// The line joining a child tile to the tile above it (collapsed).
    static let projectRailChildConnectorWidth: CGFloat = 2
    /// How far a child row is indented past a row's avatar inset (expanded).
    static let projectRailChildRowIndent: ScalableLength = 14
    /// The branch glyph's box in a child row, in place of the avatar (expanded).
    static let projectRailChildRowGlyphBox: ScalableLength = 20
}
