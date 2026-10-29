import CoreGraphics

/// Design tokens of the round-1 UI (spacing scale, radii, row and bar heights, icon sizes), named by role.
extension Layout {
    // MARK: Spacing scale

    /// Inner padding of the segmented control.
    static let spacingXXSmall: CGFloat = 2
    /// Gap between a tree row's chevron and icon; small stacks.
    static let spacingXSmall: CGFloat = 4
    /// Gap between the parts of one row (icon, name, directory, badge).
    static let rowInnerSpacing: CGFloat = 6
    /// Default gap between controls; padding around the sidebar's segmented control; banner inset.
    static let spacingMedium: CGFloat = 8
    /// Horizontal padding inside bars and banners.
    static let spacingLarge: CGFloat = 12
    /// Padding around pane content.
    static let spacingXLarge: CGFloat = 16
    /// Side padding of empty states; gap between Welcome sections.
    static let spacingXXLarge: CGFloat = 24

    // MARK: Radii

    /// Corner radius of a status badge.
    static let statusBadgeCornerRadius: CGFloat = 4
    /// Corner radius of row selections, buttons and inset banners (merge/rebase).
    static let insetCornerRadius: CGFloat = 6

    // MARK: Row heights

    /// Height of one file tree row.
    static let treeRowHeight: CGFloat = 24
    /// Height of one git change row.
    static let changeRowHeight: CGFloat = 26
    /// Height of one recent project row on the Welcome screen.
    static let recentRowHeight: CGFloat = 44
    /// Height of the repository branch row in the Changes tab.
    static let branchRowHeight: CGFloat = 24

    // MARK: Bar heights

    /// Minimum height of a notice, exit or banner bar.
    static let barMinHeight: CGFloat = 32
    /// Thickness of hairline separators and banner borders.
    static let hairlineWidth: CGFloat = 1

    // MARK: Icons and badges

    /// Small glyphs (tree chevron).
    static let smallIconSize: CGFloat = 12
    /// Row icons (tree, changes).
    static let mediumIconSize: CGFloat = 16
    /// Glyph of an empty state.
    static let emptyStateIconSize: CGFloat = 28
    /// Width and height of a git status badge.
    static let statusBadgeSize: CGFloat = 16
    /// Horizontal padding of a section count capsule.
    static let countCapsuleHorizontalPadding: CGFloat = 6
    /// Vertical padding of a section count capsule (keeps it within the header's text height).
    static let countCapsuleVerticalPadding: CGFloat = 1
    /// Thickness of the accent line on the active terminal tab's top edge (drawn inside the tab, no added height).
    static let terminalTabIndicatorHeight: CGFloat = 2

    // MARK: Fonts

    /// SF Mono size for paths and hashes.
    static let monoSmallFontSize: CGFloat = 11
    /// SF Mono size for larger monospaced text.
    static let monoFontSize: CGFloat = 12

    // MARK: Areas

    /// Widest the main area's Get Info block may become; it is centered in the pane.
    static let fileInfoMaxWidth: CGFloat = 640
    /// Width of the Welcome screen's recent projects column.
    static let recentsColumnWidth: CGFloat = 380
    /// Width of the terminal tab bar's "+" button.
    static let terminalNewTabButtonWidth: CGFloat = 36
}
