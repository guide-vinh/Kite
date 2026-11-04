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
}
