import SwiftUI

/// Floating Glass type for the chips, the breadcrumb and the sidebar header (`docs/design/floating-glass/spec.md` §6).
/// The editor tab and terminal pill titles follow the sidebar text size (`SidebarTypography.tabTitle(selected:)`,
/// `pillTitle(selected:)`). All follow the UI text size (`.uiFont(_:)`).
extension Typography {
    /// The project name in the sidebar header (13 semibold).
    static let sidebarProjectName = FontToken(size: sidebarProjectNameSize, weight: .semibold)
    /// Point size of the sidebar header's project name.
    static let sidebarProjectNameSize: CGFloat = TypeRamp.body
    /// The sidebar header's branch line (11 medium).
    static let sidebarBranchLine = FontToken(size: sidebarBranchLineSize, weight: .medium)
    /// Point size of the branch line.
    static let sidebarBranchLineSize: CGFloat = TypeRamp.secondary
    /// The branch line's glyph.
    static let sidebarBranchGlyph = FontToken.glyph(Layout.sidebarBranchGlyphSize)
    /// A navigator chip's label: 12.5, semibold when selected, medium otherwise.
    static func navigatorLabel(selected: Bool) -> FontToken {
        FontToken(size: navigatorLabelSize, weight: selected ? .semibold : .medium)
    }

    /// Point size of a navigator chip's label.
    static let navigatorLabelSize: CGFloat = TypeRamp.tab
    /// A navigator chip's glyph.
    static let navigatorGlyph = FontToken.glyph(Layout.navigatorGlyphSize)
    /// The count badge's number (10.5 semibold).
    static let countBadge = FontToken(size: countBadgeSize, weight: .semibold)
    /// Point size of the count badge's number.
    static let countBadgeSize: CGFloat = TypeRamp.caption
    /// A crumb: 11.5, medium for the last one (the file).
    static func crumb(isLast: Bool) -> FontToken {
        FontToken(size: crumbSize, weight: isLast ? .medium : .regular)
    }

    /// Point size of a crumb.
    static let crumbSize: CGFloat = TypeRamp.hint
    /// The breadcrumb's separator chevron (medium).
    static let crumbSeparator = FontToken.glyph(Layout.breadcrumbSeparatorSize, weight: .medium)
    /// An editor tab chip's file glyph.
    static let editorTabIcon = FontToken.glyph(Layout.editorTabIconSize)
    /// An editor tab chip's close glyph (semibold).
    static let editorTabClose = FontToken.glyph(Layout.editorTabCloseGlyphSize, weight: .semibold)
    /// The terminal header's New Tab glyph.
    static let terminalNewTab = FontToken.glyph(Layout.terminalNewTabGlyphSize)
    /// The terminal strip's overflow button chevron (semibold).
    static let terminalOverflowChevron = FontToken.glyph(Layout.terminalOverflowChevronSize, weight: .semibold)
    /// The terminal strip's overflow button count (10.5 semibold).
    static let terminalOverflowCount = FontToken(size: TypeRamp.caption, weight: .semibold)
    /// A terminal pill's Claude sparkle (11 pt).
    static let terminalPillClaude = FontToken.glyph(Layout.terminalPillClaudeGlyphSize)
    /// The chevron of the sparkle's agent menu (semibold).
    static let terminalAgentChevron = FontToken.glyph(Layout.terminalAgentChevronGlyphSize, weight: .semibold)
}
