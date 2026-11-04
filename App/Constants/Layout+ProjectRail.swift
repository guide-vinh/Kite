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
    /// Space below the last tile, and below the footer's last button.
    static let projectRailBottomPadding: CGFloat = 10
    /// How far the scrolling tiles fade out at the top and bottom edges (spec §2, overflow).
    static let projectRailScrollFadeHeight: CGFloat = 8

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
    /// Space between the hairline and the first button (render 01/02).
    static let projectRailFooterHairlineGap: CGFloat = 4
    /// Space between two footer buttons (pitch 34, render 01/02).
    static let projectRailFooterSpacing: CGFloat = 2
    /// A footer button's hover / pressed plate radius: the tiles' plate radius scaled to the 32 pt button.
    static let projectRailFooterPlateRadius =
        projectRailPlateRadius * projectRailFooterButtonSize / projectRailPlateSize

    // MARK: Popover

    /// Width of the hover popover.
    static let projectRailPopoverWidth: CGFloat = 290
    /// Padding inside the popover, the same on all four sides (spec 12/14; Supervisor, brief 28 fix round 3).
    static let projectRailPopoverPadding: CGFloat = 12
    /// The avatar in the popover's header.
    static let projectRailPopoverAvatarSize: CGFloat = 28
    /// Space between the popover's sections and rows.
    static let projectRailPopoverSpacing: CGFloat = 8
    /// Width of a status glyph's box in the popover (keeps the line texts aligned).
    static let projectRailPopoverGlyphBox: CGFloat = 13
    /// The dirty dot in the popover.
    static let projectRailPopoverDotSize: CGFloat = 8
    /// A key cap's padding (horizontal, vertical) and corner radius (`KeyCapView` draws every one-glyph cap with
    /// this radius, brief 28b).
    static let projectRailKeyCapPadding = CGSize(width: 5, height: 1)
    static let projectRailKeyCapRadius: CGFloat = 4
    /// Space between two key caps.
    static let projectRailKeyCapSpacing: CGFloat = 3

    // MARK: Expanded rail (spec §1, render 03)

    /// Width of the expanded rail (fixed in brief 28b; no edge-drag resizing yet).
    static let projectRailExpandedWidth: CGFloat = 212
    /// The header row ("Projects" … "6 open") under the title row, down to the first row's plate (render 03).
    static let projectRailHeaderHeight: CGFloat = 32
    /// The header's leading and trailing text inset (render 03: 16 pt; the count ends 14 pt before the hairline).
    static let projectRailHeaderLeadingInset: CGFloat = 16
    static let projectRailHeaderTrailingInset: CGFloat = 14
    /// The least leading inset of the sidebar's top row (project name) after the rail: when the rail column is wider
    /// than the traffic lights (expanded), the name starts this far after the rail's hairline (render 03: 14 pt).
    static let projectRailSidebarMinimumLeadingInset: CGFloat = 14
    /// An expanded row's plate (200 × 40 at x 6).
    static let projectRailRowPlateWidth: CGFloat = 200
    /// The rail's inset on each side of an expanded row's plate.
    static let projectRailRowInset = (projectRailExpandedWidth - projectRailRowPlateWidth) / 2
    /// Gap between two expanded rows (render 03: pitch 42).
    static let projectRailRowGap: CGFloat = 2
    /// The avatar's inset in an expanded row's plate (as in the tile: 40 pt plate, 32 pt avatar).
    static let projectRailRowAvatarInset = (projectRailPlateSize - projectRailAvatarSize) / 2
    /// Gap between the avatar and the name.
    static let projectRailRowAvatarGap: CGFloat = 10
    /// Space after the trailing glyphs, inside the plate (render 03).
    static let projectRailRowTrailingPadding: CGFloat = 10
    /// Gap between the texts and the trailing glyphs (the second line truncates before them).
    static let projectRailRowGlyphsGap: CGFloat = 6
    /// Size of a trailing status glyph, and the gap between two.
    static let projectRailRowGlyphSize: CGFloat = 13
    static let projectRailRowGlyphSpacing: CGFloat = 6
    /// The trailing dirty dot (render 03: as the collapsed badge).
    static let projectRailRowDirtyDotSize: CGFloat = 8
    /// The insertion line while dragging a tile (spec §2: 32 × 2) and its corner radius.
    static let projectRailInsertionLineSize = CGSize(width: 32, height: 2)
    static let projectRailInsertionLineRadius: CGFloat = 1
    /// The insertion line in the expanded rail: the row's plate width less this padding on each side.
    static let projectRailInsertionLinePadding: CGFloat = 4

    /// Point sizes of the expanded rail's texts: header (11), row name (13), row second line (11), footer label (13)
    /// and footer trailing key / chevron (12).
    static let projectRailHeaderTextSize: CGFloat = 11
    static let projectRailRowNameSize: CGFloat = 13
    static let projectRailRowDetailSize: CGFloat = 11
    static let projectRailFooterLabelSize: CGFloat = 13
    static let projectRailFooterTrailingSize: CGFloat = 12

    // MARK: Expanded footer

    /// An expanded footer row (glyph 16 + label 13 + trailing 12, render 03).
    static let projectRailFooterRowHeight: CGFloat = 30
    /// The glyph's and the trailing text's inset inside the row's plate.
    static let projectRailFooterRowPadding: CGFloat = 12
    /// Gap between the glyph's box and the label.
    static let projectRailFooterRowGlyphGap: CGFloat = 10
    /// Space between the full-width hairline and the first expanded row (render 03).
    static let projectRailFooterExpandedHairlineGap: CGFloat = 6
    /// The expanded footer rows' plate radius (the tiles' plate radius scaled to the 30 pt row).
    static let projectRailFooterRowPlateRadius = projectRailPlateRadius * projectRailFooterRowHeight /
        projectRailPlateSize
}
