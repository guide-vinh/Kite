import SwiftUI

/// Floating Glass type for the Welcome window (`docs/design/floating-glass/spec.md` §6, handoff item 11).
extension Typography {
    /// The app name (30 bold, tracked by `welcomeTitleTracking`).
    static let welcomeTitle = FontToken(size: welcomeTitleSize, weight: .bold)
    /// Point size of the Welcome title.
    static let welcomeTitleSize: CGFloat = TypeRamp.display
    /// Letter spacing of the Welcome title.
    static let welcomeTitleTracking: CGFloat = -0.5
    /// The tagline under the title (13).
    static let welcomeTagline = FontToken(size: welcomeTaglineSize)
    /// Point size of the tagline.
    static let welcomeTaglineSize: CGFloat = TypeRamp.body
    /// The version line (11, `TypeRamp.secondary`).
    static let welcomeVersion = FontToken(size: TypeRamp.secondary)
    /// The Open Folder… button's title (13 semibold).
    static let welcomeButton = FontToken(size: TypeRamp.body, weight: .semibold)
    /// The Open Folder… button's glyph (15).
    static let welcomeButtonGlyph = FontToken.glyph(welcomeButtonGlyphSize)
    /// Point size of the button's glyph.
    static let welcomeButtonGlyphSize: ScalableLength = 15
    /// The recents card's header (11 semibold).
    static let welcomeRecentsHeader = FontToken(size: TypeRamp.secondary, weight: .semibold)
    /// The recents card's menu glyph (14).
    static let welcomeRecentsMenu = FontToken.glyph(welcomeRecentsMenuSize)
    /// Point size of the menu glyph.
    static let welcomeRecentsMenuSize: ScalableLength = 14
    /// A recent project's name (13 semibold, the spec's "project name" role).
    static let recentName = FontToken(size: TypeRamp.body, weight: .semibold)
    /// A recent project's path (11, middle-truncated).
    static let recentPath = FontToken(size: TypeRamp.secondary)
    /// A recent project's branch, trailing (10.5, spec §2), with its `arrow.triangle.branch` glyph at the same size.
    static let recentBranch = FontToken(size: TypeRamp.caption)
    /// A recent project's avatar initials (12 semibold: spec §6, 12 in a 26–28 pt avatar).
    static let recentInitials = FontToken(size: TypeRamp.small, weight: .semibold)
    /// The warning glyph of the badge on a missing project's avatar.
    static let missingBadge = FontToken.glyph(Layout.missingBadgeGlyphSize, weight: .bold)
}
