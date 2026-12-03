import SwiftUI

/// Project rail metrics (project rail spec §1, collapsed rail).
extension Layout {
    // MARK: Column

    /// The collapsed tile's design width: the tile metrics below (plate, avatar, badges) are drawn for a rail this wide
    /// (Floating Glass spec §2). The collapsed rail itself is `projectRailCollapsedWidth(at:)`, never narrower.
    static let projectRailWidth: ScalableLength = 52
    /// The least width of the collapsed rail (RAILCENTER, ADR 2026-12-01 collapsed-rail-centred): the panel after it,
    /// one `panelGutter` on, starts `windowButtonsPanelGap` after the zoom button, so the rail runs from the window's
    /// edge to that panel, under the traffic lights (which do not scale), and nothing is left over on its right.
    static let projectRailCollapsedMinimumWidth: CGFloat =
        trafficLightsTrailingEdge + windowButtonsPanelGap - panelGutter
    /// The most a collapsed tile grows beyond its design size to fill a wider rail (avatar 32 → 40 pt at Medium).
    static let projectRailTileMaximumGrowth: CGFloat = 1.25
    /// Space above the first tile.
    static let projectRailTopPadding: ScalableLength = 8
    /// Space below the last tile, and below the footer's last button.
    static let projectRailBottomPadding: ScalableLength = 10

    // MARK: Tile

    /// Height of a tile (its hit area is the rail's width by this).
    static let projectRailTileHeight: ScalableLength = 40
    /// Gap between two tiles (pitch 44).
    static let projectRailTileGap: ScalableLength = 4
    /// The avatar's side.
    static let projectRailAvatarSize: ScalableLength = 32
    /// The initials' point size (semibold, white).
    static let projectRailInitialsSize: CGFloat = 13
    /// How far wide initials (e.g. "WW", emoji) may shrink to stay inside a smaller avatar.
    static let projectRailInitialsMinimumScale: CGFloat = 0.7
    /// A project icon with transparency (`ProjectIconFit.inset`) keeps this share of the avatar's side free on each
    /// side, on the white plate (4 pt of the rail's 32 pt avatar), so the corners do not cut it.
    static let projectIconTransparentInset: CGFloat = 0.125
    /// An icon that fills the avatar (`ProjectIconFit.fill`) is drawn this share larger than the avatar, centred
    /// (5 % of its side past each edge), so its own edge, rounded corners and any opaque white corners it was exported
    /// with fall outside the avatar's clip and only the clip's edge is anti-aliased (RAILCORNER: no light fringe at
    /// the corners). Sized for the roundest icon that still fills (corner radius about 0.3 of its side).
    static let projectIconFillOverscan: CGFloat = 0.1
    /// Width of the hairline around that plate (ADR 2026-11-30 icon-plate-hairline), drawn inside the avatar's shape at
    /// its corner radius (`Layout.Radius.avatar` in the rail, the caller's `cornerRadius` elsewhere).
    static let projectIconPlateHairlineWidth: CGFloat = hairlineWidth
    /// The hover / active plate's side.
    static let projectRailPlateSize: ScalableLength = 40
    /// Width of the focus ring drawn on the plate.
    static let projectRailFocusRingWidth: CGFloat = 2
    /// The active indicator bar flush with the rail's left edge.
    static let projectRailActiveBarSize = CGSize(width: 3, height: 20)
    /// The bar's trailing corner radius.
    static let projectRailActiveBarRadius: CGFloat = 2

    // MARK: Badges

    /// The Claude disc (top-right).
    static let projectRailClaudeBadgeSize: ScalableLength = 14
    /// The sparkle glyph in the Claude disc.
    static let projectRailClaudeGlyphSize: ScalableLength = 8
    /// The width Codex's code glyph is fitted into inside the 14 pt agent disc (POL2): the glyph is wider than tall,
    /// so at the sparkle's point size it would touch the disc's edge.
    static let projectRailAgentGlyphBox: ScalableLength = 9
    /// The terminal-running dot (bottom-right).
    static let projectRailTerminalBadgeSize: ScalableLength = 9
    /// The uncommitted-changes dot (bottom-left).
    static let projectRailDirtyBadgeSize: ScalableLength = 8
    /// The thin ring in the rail's colour around every badge, separating it from the avatar it sits on (ADR 2026-12-02
    /// rail-badges-without-cut-outs). Thin enough that the top tile's agent disc stays out of the gap's middle line.
    static let projectRailBadgeSeparatorWidth: CGFloat = 1
    /// The hollow terminal dot's ring on a selected expanded row (`ProjectRailRowGlyphs`).
    static let projectRailBadgeRingWidth: CGFloat = 2
    /// How far a badge's centre sits inside the avatar's corner.
    static let projectRailBadgeInset: ScalableLength = 2

    // MARK: Footer

    /// The footer's icon buttons.
    static let projectRailFooterButtonSize: ScalableLength = 32
    /// The footer's glyphs.
    static let projectRailFooterGlyphSize: ScalableLength = 16
    /// Width of the hairline above the footer.
    static let projectRailFooterHairlineWidth: ScalableLength = 24
    /// Space between the hairline and the first button (render 01/02).
    static let projectRailFooterHairlineGap: ScalableLength = 4
    /// Space between two footer buttons (pitch 34, render 01/02).
    static let projectRailFooterSpacing: ScalableLength = 2

    // MARK: Coordinator tile (step 52)

    /// Space between the coordinator tile and the hairline under it, which separates it from the projects.
    static let projectRailCoordinatorHairlineGap: ScalableLength = 4

    // MARK: Popover

    /// Space between a tile's trailing edge (the rail's) and its hover hint (spec §1: 8 pt right of the rail).
    static let projectRailHintGap: ScalableLength = 8
    /// Width of the hover popover.
    static let projectRailPopoverWidth: ScalableLength = 290
    /// Padding inside the popover, the same on all four sides (spec 12/14; Supervisor, brief 28 fix round 3).
    static let projectRailPopoverPadding: ScalableLength = 12
    /// The avatar in the popover's header.
    static let projectRailPopoverAvatarSize: ScalableLength = 28
    /// Space between the popover's sections and rows.
    static let projectRailPopoverSpacing: ScalableLength = 8
    /// Width of a status glyph's box in the popover (keeps the line texts aligned).
    static let projectRailPopoverGlyphBox: ScalableLength = 13
    /// The dirty dot in the popover.
    static let projectRailPopoverDotSize: ScalableLength = 8
    /// Space between two key caps.
    static let projectRailKeyCapSpacing: ScalableLength = 3

    // MARK: Expanded rail (spec §1, render 03)

    /// Width of the expanded rail (fixed in brief 28b; no edge-drag resizing yet).
    static let projectRailExpandedWidth: ScalableLength = 212
    /// The header row ("Projects" … "6 open") under the title row, down to the first row's plate (render 03).
    static let projectRailHeaderHeight: ScalableLength = 32
    /// The header's leading and trailing text inset (render 03: 16 pt; the count ends 14 pt before the hairline).
    static let projectRailHeaderLeadingInset: ScalableLength = 16
    static let projectRailHeaderTrailingInset: ScalableLength = 14
    /// The least leading inset of the sidebar's top row (project name) after the rail: when the rail column is wider
    /// than the traffic lights (expanded), the name starts this far after the rail's hairline (render 03: 14 pt).
    static let projectRailSidebarMinimumLeadingInset: ScalableLength = 14
    /// An expanded row's plate (200 × 40 at x 6).
    static let projectRailRowPlateWidth: ScalableLength = 200
    /// The rail's inset on each side of an expanded row's plate.
    static let projectRailRowInset = ScalableLength((projectRailExpandedWidth.base - projectRailRowPlateWidth.base) / 2)
    /// Gap between two expanded rows (render 03: pitch 42).
    static let projectRailRowGap: ScalableLength = 2
    /// The avatar's inset in an expanded row's plate (as in the tile: 40 pt plate, 32 pt avatar).
    static let projectRailRowAvatarInset = ScalableLength((projectRailPlateSize.base - projectRailAvatarSize.base) / 2)
    /// Gap between the avatar and the name.
    static let projectRailRowAvatarGap: ScalableLength = 10
    /// Space after the trailing glyphs, inside the plate (render 03).
    static let projectRailRowTrailingPadding: ScalableLength = 10
    /// Gap between the texts and the trailing glyphs (the second line truncates before them).
    static let projectRailRowGlyphsGap: ScalableLength = 6
    /// Size of a trailing status glyph, and the gap between two.
    static let projectRailRowGlyphSize: ScalableLength = 13
    static let projectRailRowGlyphSpacing: ScalableLength = 6
    /// The trailing dirty dot (render 03: as the collapsed badge).
    static let projectRailRowDirtyDotSize: ScalableLength = 8
    /// The insertion line while dragging a tile (spec §2: 32 × 2) and its corner radius.
    static let projectRailInsertionLineSize = CGSize(width: 32, height: 2)
    static let projectRailInsertionLineRadius: CGFloat = 1
    /// The insertion line in the expanded rail: the row's plate width less this padding on each side.
    static let projectRailInsertionLinePadding: ScalableLength = 4

    /// Point sizes of the expanded rail's texts: header (11), row name (13), row second line (11), footer label (13)
    /// and footer trailing key / chevron (12).
    static let projectRailHeaderTextSize: CGFloat = 11
    static let projectRailRowNameSize: CGFloat = 13
    static let projectRailRowDetailSize: CGFloat = 11
    static let projectRailFooterLabelSize: CGFloat = 13
    static let projectRailFooterTrailingSize: CGFloat = 12

    // MARK: Expanded footer

    /// An expanded footer row (glyph 16 + label 13 + trailing 12, render 03).
    static let projectRailFooterRowHeight: ScalableLength = 30
    /// The glyph's and the trailing text's inset inside the row's plate.
    static let projectRailFooterRowPadding: ScalableLength = 12
    /// Gap between the glyph's box and the label.
    static let projectRailFooterRowGlyphGap: ScalableLength = 10
    /// Space between the full-width hairline and the first expanded row (render 03).
    static let projectRailFooterExpandedHairlineGap: ScalableLength = 6

    // MARK: Collapsed width (RAILCENTER)

    /// The collapsed rail's width at `scale`: the scaled design width, or the traffic lights' need when that is wider.
    static func projectRailCollapsedWidth(at scale: UIScale) -> CGFloat {
        max(scale.length(projectRailWidth), projectRailCollapsedMinimumWidth)
    }

    /// The scale a collapsed tile is drawn at: `scale`, grown as the rail is wider than the tile's design width (so
    /// the tile keeps its proportions and its margins stay equal), at most by `projectRailTileMaximumGrowth`.
    static func projectRailTileScale(at scale: UIScale) -> UIScale {
        let growth = projectRailCollapsedWidth(at: scale) / scale.length(projectRailWidth)
        return UIScale(factor: scale.factor * min(growth, projectRailTileMaximumGrowth))
    }
}

/// The coordinator tile's state marks (HUBINTRO).
extension Layout {
    /// The "working" ring around the tile's 16 pt glyph.
    static let projectRailCoordinatorRingSize: ScalableLength = 24
    /// The "needs you" dot on the glyph's top-trailing corner (the rail tile's bell badge size).
    static let projectRailCoordinatorAttentionDotSize: ScalableLength = 7
    /// How far the dot's centre sits out of the glyph's corner.
    static let projectRailCoordinatorAttentionDotOffset: ScalableLength = 3
}
