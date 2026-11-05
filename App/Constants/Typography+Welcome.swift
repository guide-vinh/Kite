import SwiftUI

/// Floating Glass type for the Welcome window (`docs/design/floating-glass/spec.md` §6, handoff item 11).
extension Typography {
    /// The app name (30 bold, tracked by `welcomeTitleTracking`).
    static let welcomeTitle = Font.system(size: welcomeTitleSize, weight: .bold)
    /// Point size of the Welcome title.
    static let welcomeTitleSize: CGFloat = TypeRamp.display
    /// Letter spacing of the Welcome title.
    static let welcomeTitleTracking: CGFloat = -0.5
    /// The tagline under the title (13).
    static let welcomeTagline = Font.system(size: welcomeTaglineSize)
    /// Point size of the tagline.
    static let welcomeTaglineSize: CGFloat = TypeRamp.body
    /// The version line (11, `TypeRamp.secondary`).
    static let welcomeVersion = Font.system(size: TypeRamp.secondary)
    /// The Open Folder… button's title (13 semibold).
    static let welcomeButton = Font.system(size: TypeRamp.body, weight: .semibold)
    /// The Open Folder… button's glyph (15).
    static let welcomeButtonGlyph = Font.system(size: welcomeButtonGlyphSize)
    /// Point size of the button's glyph.
    static let welcomeButtonGlyphSize: CGFloat = 15
    /// The recents card's header (11 semibold).
    static let welcomeRecentsHeader = Font.system(size: TypeRamp.secondary, weight: .semibold)
    /// The recents card's menu glyph (14).
    static let welcomeRecentsMenu = Font.system(size: welcomeRecentsMenuSize)
    /// Point size of the menu glyph.
    static let welcomeRecentsMenuSize: CGFloat = 14
    /// A recent project's name (13 semibold, the spec's "project name" role).
    static let recentName = Font.system(size: TypeRamp.body, weight: .semibold)
    /// A recent project's path (11, middle-truncated).
    static let recentPath = Font.system(size: TypeRamp.secondary)
    /// A recent project's branch, trailing (10.5, spec §2), with its `arrow.triangle.branch` glyph at the same size.
    static let recentBranch = Font.system(size: TypeRamp.caption)
    /// A recent project's avatar initials (12 semibold: spec §6, 12 in a 26–28 pt avatar).
    static let recentInitials = Font.system(size: TypeRamp.small, weight: .semibold)
    /// The warning glyph of the badge on a missing project's avatar.
    static let missingBadge = Font.system(size: Layout.missingBadgeGlyphSize, weight: .bold)
}
