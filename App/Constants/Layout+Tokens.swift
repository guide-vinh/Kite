import CoreGraphics

/// Design tokens of the round-1 UI (spacing scale, radii, row and bar heights, icon sizes), named by role.
extension Layout {
    // MARK: Spacing scale

    /// Inner padding of the segmented control.
    static let spacingXXSmall: ScalableLength = 2
    /// Gap between a tree row's chevron and icon; small stacks.
    static let spacingXSmall: ScalableLength = 4
    /// Gap between the parts of one row (icon, name, directory, badge).
    static let rowInnerSpacing: ScalableLength = 6
    /// Default gap between controls; padding around the sidebar's segmented control; banner inset.
    static let spacingMedium: ScalableLength = 8
    /// Horizontal padding inside bars and banners.
    static let spacingLarge: ScalableLength = 12
    /// Padding around pane content.
    static let spacingXLarge: ScalableLength = 16
    /// Side padding of empty states; gap between Welcome sections.
    static let spacingXXLarge: ScalableLength = 24

    // MARK: Radii

    /// Corner radius of a status badge.
    static let statusBadgeCornerRadius: CGFloat = 4
    /// Corner radius of row selections and buttons.
    static let insetCornerRadius: CGFloat = 6
    /// Gap between a row's selection fill and the sidebar's edges (inside the native selection's own inset, so
    /// the Kite selection fully covers it).
    static let selectionHorizontalInset: CGFloat = 8

    // MARK: Row heights

    /// Height of one file tree row.
    static let treeRowHeight: ScalableLength = 24
    /// Height of one git change row.
    static let changeRowHeight: ScalableLength = 24

    // MARK: Bar heights

    /// Minimum height of a notice, exit or banner bar.
    static let barMinHeight: ScalableLength = 32
    /// Height of a button on such a bar (`BarButtonStyle`: Restart, Resume), inside the bar's 32 pt at every size.
    static let barButtonHeight: ScalableLength = 22
    /// Space before and after a bar button's title.
    static let barButtonHorizontalPadding: ScalableLength = 10
    /// Thickness of hairline separators and banner borders.
    static let hairlineWidth: CGFloat = 1

    // MARK: Icons and badges

    /// Small glyphs (tree chevron).
    static let smallIconSize: ScalableLength = 12
    /// Row icons (tree, changes).
    static let mediumIconSize: ScalableLength = 16
    /// A file-type SF Symbol in the tree and Changes rows (Floating Glass spec §7: 15 pt), centred in `mediumIconSize`.
    static let fileSymbolPointSize: ScalableLength = 15
    /// Width and height of a git status badge.
    static let statusBadgeSize: ScalableLength = 16

    // MARK: Section headers and chips

    /// Letter spacing of the uppercase section headers (CONFLICTED, RECENT PROJECTS).
    static let sectionHeaderTracking: CGFloat = 0.6
    /// Horizontal padding of the ↑↓ chip.
    static let chipHorizontalPadding: ScalableLength = 7
    /// Vertical padding of the ↑↓ chip.
    static let chipVerticalPadding: ScalableLength = 2

    // MARK: Fonts

    /// SF Mono size for paths and hashes.
    static let monoSmallFontSize: CGFloat = 11
    /// SF Mono size for the Get Info path.
    static let monoPathFontSize: CGFloat = 11.5
    /// SF Mono size for larger monospaced text.
    static let monoFontSize: CGFloat = 12

    // MARK: Areas

    /// Widest the main area's Get Info block (header and card) may become; it is centered in the pane.
    static let fileInfoMaxWidth: ScalableLength = 560
    /// Accessibility sort priority of a row part that is drawn first but read last (a change row's status badge).
    static let trailingAccessibilitySortPriority: Double = -1
}
