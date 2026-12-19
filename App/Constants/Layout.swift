import AppKit
import SwiftUI

/// Every size, spacing, padding and opacity used by the app's views.
enum Layout {
    // MARK: Window

    /// Smallest window width (UX2-01; 640 before): the collapsed rail, the sidebar at its minimum and a main area whose
    /// terminal shows 53 columns at Medium (37 before), 79 with the sidebar hidden. Half of a 1440 pt screen, so
    /// side-by-side tiling still fits the smallest current laptop display setting.
    static let windowMinWidth: ScalableLength = 720
    /// Smallest window height; leaves room for the main area minimum plus the bottom panel minimum.
    static let windowMinHeight: ScalableLength = 420
    /// Window width on first launch.
    static let windowDefaultWidth: CGFloat = 1100
    /// Window height on first launch.
    static let windowDefaultHeight: CGFloat = 720

    // MARK: Workspace split

    /// Sidebar width used when nothing is stored: the Medium value (`sidebarDefaultWidth(at:)` follows the text size).
    static let sidebarDefaultWidth: Double = 260
    /// Narrowest the sidebar can be dragged (Floating Glass spec §2: 220, so the navigator's Files and Changes chips
    /// and the count badge fit in Vietnamese).
    static let sidebarMinWidth: Double = 220
    /// Widest the sidebar can be dragged.
    static let sidebarMaxWidth: Double = 480
    /// Bottom panel height used when nothing is stored (Kite Sky: fits a 16-line session; the 720 pt default window
    /// keeps 376 pt for the main area, above `mainAreaMinHeight`).
    static let bottomPanelDefaultHeight: Double = 344
    /// Shortest the bottom panel can be dragged. It has no fixed maximum (brief 42 B): it can grow until the main area
    /// above it is at `mainAreaMinHeight(at:)` (`WorkspaceSplitCoordinator`).
    static let bottomPanelMinHeight: Double = 100
    /// Narrowest the main area may ever become (the window minimum guarantees it).
    static let mainAreaMinWidth: Double = 300
    /// The main area width the sidebar gives way to, on a drag and on a window resize (UX2-01, `SidebarWidthRule`):
    /// 80 terminal columns at the default terminal font (12.5 pt, about 7.5 pt a cell), plus the terminal's padding
    /// and the main panel's gutters. Not scaled: the terminal font does not follow the UI text size.
    static let mainAreaTerminalWidth: Double = 680
    /// The part of `mainAreaMinHeight(at:)` that does not follow the UI text size: the 12 pt of gutters around the
    /// editor panel, plus the banners' hairlines and rounding (4).
    static let mainAreaMinHeightChrome: Double = 16

    /// Shortest the main area may become when the bottom panel is dragged: room for the editor panel's tab band
    /// (Medium 40), path bar (24), an error banner and a tab banner (32 each), all at `scale`, plus
    /// `mainAreaMinHeightChrome` (Floating Glass piece B; 120 before the path bar). Medium: 144.
    static func mainAreaMinHeight(at scale: UIScale) -> Double {
        let bands = scale.length(editorTabBandHeight) + scale.length(breadcrumbHeight)
        let banners = scale.length(barMinHeight) + scale.length(barMinHeight)
        return Double(bands + banners) + mainAreaMinHeightChrome
    }

    /// Smallest pane size change (in points) treated as a divider move; smaller differences are pixel rounding.
    static let paneSizeChangeThreshold: Double = 1
    /// Holding priority of the sidebar and bottom panel: higher than the main area so window resizes go there.
    static let sidePaneHoldingPriority = NSLayoutConstraint.Priority(rawValue: 260)
    /// Holding priority of the main area: the lowest, so it absorbs window resizes.
    static let mainPaneHoldingPriority = NSLayoutConstraint.Priority(rawValue: 250)

    // MARK: Terminal

    /// Terminal font size used when nothing is stored.
    static let terminalDefaultFontSize: Double = 12.5
    /// The width a long-titled terminal pill shrinks to before the strip scrolls, and the widest a pill is while it
    /// scrolls (step 50 W5: pills fit their titles, `terminalTabInlineMinWidth` is the floor of every pill).
    static let terminalTabMinWidth: ScalableLength = 120
    /// Widest a terminal tab may become (tabs fit their titles and are left-aligned up to this).
    static let terminalTabMaxWidth: ScalableLength = 220
    /// Vertical padding around the terminal view inside its panel.
    static let terminalContentVerticalPadding: CGFloat = 12
    /// Horizontal padding around the terminal view inside its panel.
    static let terminalContentHorizontalPadding: CGFloat = 16
    /// Opacity of a hidden (non-selected) terminal tab's content; it stays alive but invisible.
    static let hiddenOpacity: Double = 0

    // MARK: Welcome screen

    /// Opacity of the accent in the glow's centre in light mode (it fades to clear at the ellipse's edge).
    static let welcomeGlowOpacity: Double = 0.16
    /// Opacity of the accent in the glow's centre in dark mode: stronger, so the blue glow reads on navy. The
    /// subtitle over the centre still meets 4.5:1 (contrast guard).
    static let welcomeGlowOpacityDark: Double = 0.19
    /// Where the glow's shoulder stop sits (fraction of the ellipse radius): the glow stays bright around the icon.
    static let welcomeGlowShoulderLocation: Double = 0.45
    /// The glow's opacity at the shoulder stop, as a fraction of its centre opacity.
    static let welcomeGlowShoulderLevel: Double = 0.85
    /// Horizontal padding inside a key cap (spec §9).
    static let keyCapHorizontalPadding: ScalableLength = 5
    /// Vertical padding inside a key cap.
    static let keyCapVerticalPadding: ScalableLength = 2
    /// Opacity of normal, fully visible content.
    static let fullOpacity: Double = 1

    // MARK: Sidebar

    /// Horizontal indent of one tree level (the chevron plus the gap to the icon).
    static let treeIndentPerLevel: ScalableLength = 14
    /// Insets of a sidebar list row (tree and changes): no vertical inset, so a row is exactly its 24 / 26 pt
    /// height (the sidebar list's default vertical insets made rows ≈32 pt).
    static let sidebarRowInsets = EdgeInsets()
    /// Width reserved for the disclosure chevron of a tree row (leaf rows keep the same space empty).
    static let treeDisclosureWidth: ScalableLength = 12
    /// Room on each side of a tree row's disclosure button where a press is still the button's, not the list's table's
    /// (`TreeRowPress.disclosureSpan`).
    static let treeDisclosureHitSlop: CGFloat = 4
    /// Width of one tree indent guide line.
    static let treeIndentGuideWidth: CGFloat = 1
    /// Width of the name sheet (New File…, New Folder…, Rename…).
    static let nameSheetWidth: ScalableLength = 360
    /// Width of New AI Session in New Worktree…'s name sheet (G5): the name sheet's, plus room for the folder path.
    static let worktreeSheetWidth: ScalableLength = 440
    /// Width of the trust sheet shown before a git action in a repository with code of its own (GITTRUST): room for
    /// a config key and a short command on one line.
    static let repositoryTrustSheetWidth: ScalableLength = 480

    // MARK: File details

    /// Size of the real icon of the main area's Get Info block (design: 64–96).
    static let fileDetailIconSize: ScalableLength = 64
    /// Gap between the Get Info icon and its name / path.
    static let fileDetailIconTitleGap: ScalableLength = 16
    /// Gap between the Get Info header (icon, name, path) and its card.
    static let fileDetailCardGap: ScalableLength = 24
    /// Height of one Get Info card row.
    static let cardRowHeight: ScalableLength = 34
    /// Inset of the hairlines between card rows from the card's edges.
    static let cardHairlineInset: ScalableLength = 14
    /// Horizontal padding of a card row's key and value.
    static let cardRowHorizontalPadding: ScalableLength = 16
    /// Width of the card's key column (keys are left-aligned in it; values start after it).
    static let cardKeyColumnWidth: ScalableLength = 92
    /// Point size of an SF Symbol shown in place of a real icon, relative to the icon's box (16 pt row → 13 pt,
    /// the body size the round-1 row symbols had).
    static let symbolToIconScale: CGFloat = 0.8
}
