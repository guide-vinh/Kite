import SwiftUI

/// The project rail's type (project rail spec §1).
extension Typography {
    /// A rail avatar's initials (13 semibold, white).
    static let railInitials = FontToken(size: Layout.projectRailInitialsSize, weight: .semibold)
    /// The popover's project name (headline).
    static let railPopoverName = FontToken.style(.headline)
    /// The popover's path (SF Mono, small, secondary).
    static let railPopoverPath = monoSmall
    /// The popover's branch and status lines.
    static let railPopoverLine = FontToken.style(.callout)
    /// The popover's "Click to switch" hint (caption, secondary).
    static let railPopoverHint = FontToken.style(.caption)
    /// A status glyph in the popover.
    static let railPopoverGlyph = FontToken.glyph(Layout.projectRailPopoverGlyphBox)
    /// The popover's 8 pt uncommitted-changes dot (in the 13 pt glyph box).
    static let railPopoverDot = FontToken.glyph(Layout.projectRailPopoverDotSize)
    /// The sparkle in the Claude disc.
    static let railClaudeGlyph = FontToken.glyph(Layout.projectRailClaudeGlyphSize, weight: .bold)
    /// The footer's glyphs.
    static let railFooterGlyph = FontToken.glyph(Layout.projectRailFooterGlyphSize)
    /// The coordinator's glyph beside its introduction's title (HUBINTRO).
    static let coordinatorIntroGlyph = FontToken.glyph(Layout.coordinatorIntroGlyphSize)
    /// The overflowing rail's "+N" count (13 semibold, as the footer labels' size; UX2-16).
    static let railMoreCount = FontToken(size: Layout.projectRailFooterLabelSize, weight: .semibold)

    // MARK: Expanded rail (render 03)

    /// "Projects" in the expanded header (11 semibold, secondary).
    static let railHeaderTitle = FontToken(size: Layout.projectRailHeaderTextSize, weight: .semibold)
    /// "6 open" in the expanded header (11 regular, secondary).
    static let railHeaderCount = FontToken(size: Layout.projectRailHeaderTextSize)
    /// An expanded row's name: 13 medium, semibold for the current project.
    static let railRowName = FontToken(size: Layout.projectRailRowNameSize, weight: .medium)
    static let railRowNameCurrent = FontToken(size: Layout.projectRailRowNameSize, weight: .semibold)
    /// An expanded row's second line (11 regular, secondary).
    static let railRowDetail = FontToken(size: Layout.projectRailRowDetailSize)
    /// An expanded footer row's label (13) and its trailing key text / chevron (12, secondary).
    static let railFooterLabel = FontToken(size: Layout.projectRailFooterLabelSize)
    static let railFooterTrailing = FontToken(size: Layout.projectRailFooterTrailingSize)
}
