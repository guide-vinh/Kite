import SwiftUI

/// Project rail metrics (project rail spec §1, collapsed rail).
extension Layout {
    // MARK: Column

    /// Width of the collapsed rail.
    static let projectRailWidth: CGFloat = 52
    /// The hairline on the rail's right edge.
    static let projectRailHairlineWidth: CGFloat = 1
    /// Space the rail takes from the sidebar column: the rail plus its hairline.
    static let projectRailColumnWidth = Double(projectRailWidth + projectRailHairlineWidth)
    /// Space above the first tile.
    static let projectRailTopPadding: CGFloat = 8
    /// Space below the last tile.
    static let projectRailBottomPadding: CGFloat = 10

    // MARK: Tile

    /// Height of a tile (its hit area is the rail's width by this).
    static let projectRailTileHeight: CGFloat = 40
    /// Gap between two tiles (pitch 44).
    static let projectRailTileGap: CGFloat = 4
    /// The avatar's side.
    static let projectRailAvatarSize: CGFloat = 32
    /// The avatar's corner radius (continuous).
    static let projectRailAvatarRadius: CGFloat = 8
    /// The initials' point size (semibold, white).
    static let projectRailInitialsSize: CGFloat = 13
    /// How far wide initials (e.g. "WW", emoji) may shrink to stay inside a smaller avatar.
    static let projectRailInitialsMinimumScale: CGFloat = 0.7
    /// The hover / active plate's side.
    static let projectRailPlateSize: CGFloat = 40
    /// The plate's corner radius (concentric with the avatar: 8 + 4 inset).
    static let projectRailPlateRadius: CGFloat = 12
    /// Width of the focus ring drawn on the plate.
    static let projectRailFocusRingWidth: CGFloat = 2
    /// The active indicator bar flush with the rail's left edge.
    static let projectRailActiveBarSize = CGSize(width: 3, height: 20)
    /// The bar's trailing corner radius.
    static let projectRailActiveBarRadius: CGFloat = 2

    // MARK: Badges

    /// The Claude disc (top-right).
    static let projectRailClaudeBadgeSize: CGFloat = 14
    /// The sparkle glyph in the Claude disc.
    static let projectRailClaudeGlyphSize: CGFloat = 8
    /// The terminal-running dot (bottom-right).
    static let projectRailTerminalBadgeSize: CGFloat = 9
    /// The uncommitted-changes dot (bottom-left).
    static let projectRailDirtyBadgeSize: CGFloat = 8
    /// The cut-out ring around every badge, in the colour behind it.
    static let projectRailBadgeRingWidth: CGFloat = 2
    /// How far a badge's centre sits inside the avatar's corner.
    static let projectRailBadgeInset: CGFloat = 2

    // MARK: Footer

    /// The footer's icon buttons.
    static let projectRailFooterButtonSize: CGFloat = 32
    /// The footer's glyphs.
    static let projectRailFooterGlyphSize: CGFloat = 16
    /// Width of the hairline above the footer.
    static let projectRailFooterHairlineWidth: CGFloat = 24
    /// Space between the footer's parts.
    static let projectRailFooterSpacing: CGFloat = 6

    // MARK: Popover

    /// Width of the hover popover.
    static let projectRailPopoverWidth: CGFloat = 290
    /// Vertical padding inside the popover.
    static let projectRailPopoverVerticalPadding: CGFloat = 12
    /// Horizontal padding inside the popover.
    static let projectRailPopoverHorizontalPadding: CGFloat = 14
    /// The avatar in the popover's header.
    static let projectRailPopoverAvatarSize: CGFloat = 28
    /// Space between the popover's sections and rows.
    static let projectRailPopoverSpacing: CGFloat = 8
    /// Width of a status glyph's box in the popover (keeps the line texts aligned).
    static let projectRailPopoverGlyphBox: CGFloat = 13
    /// The dirty dot in the popover.
    static let projectRailPopoverDotSize: CGFloat = 8
    /// A key cap's padding (horizontal, vertical) and corner radius.
    static let projectRailKeyCapPadding = CGSize(width: 5, height: 1)
    static let projectRailKeyCapRadius: CGFloat = 4
    /// Space between two key caps.
    static let projectRailKeyCapSpacing: CGFloat = 3
}
