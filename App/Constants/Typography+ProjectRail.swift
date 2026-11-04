import SwiftUI

/// The project rail's type (project rail spec §1).
extension Typography {
    /// A rail avatar's initials (13 semibold, white).
    static let railInitials = Font.system(size: Layout.projectRailInitialsSize, weight: .semibold)
    /// The popover's project name (headline).
    static let railPopoverName = Font.headline
    /// The popover's path (SF Mono, small, secondary).
    static let railPopoverPath = monoSmall
    /// The popover's branch and status lines.
    static let railPopoverLine = Font.callout
    /// The popover's "Click to switch" hint (caption, secondary).
    static let railPopoverHint = Font.caption
    /// A status glyph in the popover.
    static let railPopoverGlyph = Font.system(size: Layout.projectRailPopoverGlyphBox)
    /// The popover's 8 pt uncommitted-changes dot (in the 13 pt glyph box).
    static let railPopoverDot = Font.system(size: Layout.projectRailPopoverDotSize)
    /// The sparkle in the Claude disc.
    static let railClaudeGlyph = Font.system(size: Layout.projectRailClaudeGlyphSize, weight: .bold)
    /// The footer's glyphs.
    static let railFooterGlyph = Font.system(size: Layout.projectRailFooterGlyphSize)

    // MARK: Expanded rail (render 03)

    /// "Projects" in the expanded header (11 semibold, secondary).
    static let railHeaderTitle = Font.system(size: Layout.projectRailHeaderTextSize, weight: .semibold)
    /// "6 open" in the expanded header (11 regular, secondary).
    static let railHeaderCount = Font.system(size: Layout.projectRailHeaderTextSize)
    /// An expanded row's name: 13 medium, semibold for the current project.
    static let railRowName = Font.system(size: Layout.projectRailRowNameSize, weight: .medium)
    static let railRowNameCurrent = Font.system(size: Layout.projectRailRowNameSize, weight: .semibold)
    /// An expanded row's second line (11 regular, secondary).
    static let railRowDetail = Font.system(size: Layout.projectRailRowDetailSize)
    /// An expanded footer row's label (13) and its trailing key text / chevron (12, secondary).
    static let railFooterLabel = Font.system(size: Layout.projectRailFooterLabelSize)
    static let railFooterTrailing = Font.system(size: Layout.projectRailFooterTrailingSize)
}
