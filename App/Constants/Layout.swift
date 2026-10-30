import AppKit
import SwiftUI

/// Every size, spacing, padding and opacity used by the app's views.
enum Layout {
    // MARK: Window

    /// Smallest window width; leaves room for the sidebar minimum plus the main area minimum.
    static let windowMinWidth: CGFloat = 640
    /// Smallest window height; leaves room for the main area minimum plus the bottom panel minimum.
    static let windowMinHeight: CGFloat = 420
    /// Window width on first launch.
    static let windowDefaultWidth: CGFloat = 1100
    /// Window height on first launch.
    static let windowDefaultHeight: CGFloat = 720

    // MARK: Workspace split

    /// Sidebar width used when nothing is stored.
    static let sidebarDefaultWidth: Double = 260
    /// Narrowest the sidebar can be dragged.
    static let sidebarMinWidth: Double = 190
    /// Widest the sidebar can be dragged.
    static let sidebarMaxWidth: Double = 480
    /// Bottom panel height used when nothing is stored (Kite Sky: fits a 16-line session; the 720 pt default window
    /// keeps 376 pt for the main area, above `mainAreaMinHeight`).
    static let bottomPanelDefaultHeight: Double = 344
    /// Shortest the bottom panel can be dragged.
    static let bottomPanelMinHeight: Double = 100
    /// Tallest the bottom panel can be dragged.
    static let bottomPanelMaxHeight: Double = 600
    /// Narrowest the main area may become when the sidebar is dragged.
    static let mainAreaMinWidth: Double = 300
    /// Shortest the main area may become when the bottom panel is dragged.
    static let mainAreaMinHeight: Double = 120
    /// Smallest pane size change (in points) treated as a divider move; smaller differences are pixel rounding.
    static let paneSizeChangeThreshold: Double = 1
    /// Holding priority of the sidebar and bottom panel: higher than the main area so window resizes go there.
    static let sidePaneHoldingPriority = NSLayoutConstraint.Priority(rawValue: 260)
    /// Holding priority of the main area: the lowest, so it absorbs window resizes.
    static let mainPaneHoldingPriority = NSLayoutConstraint.Priority(rawValue: 250)

    // MARK: Terminal

    /// Terminal font size used when nothing is stored.
    static let terminalDefaultFontSize: Double = 12.5
    /// Height of the terminal tab bar.
    static let terminalTabBarHeight: CGFloat = 34
    /// Narrowest a terminal tab may become; with more tabs than fit, the tab strip scrolls.
    static let terminalTabMinWidth: CGFloat = 120
    /// Widest a terminal tab may become (tabs are natural-width and left-aligned up to this).
    static let terminalTabMaxWidth: CGFloat = 220
    /// Diameter of the green dot before a running tab's title.
    static let terminalRunningDotSize: CGFloat = 6
    /// Horizontal padding inside a terminal tab (before the dot, after the close button).
    static let terminalTabHorizontalPadding: CGFloat = 12
    /// Vertical padding around the terminal view inside its panel.
    static let terminalContentVerticalPadding: CGFloat = 12
    /// Horizontal padding around the terminal view inside its panel.
    static let terminalContentHorizontalPadding: CGFloat = 16
    /// Point size of a terminal tab's close glyph.
    static let terminalTabCloseGlyphSize: CGFloat = 9
    /// Opacity of a hidden (non-selected) terminal tab's content; it stays alive but invisible.
    static let hiddenOpacity: Double = 0

    // MARK: Welcome screen

    /// Size of the app icon on the welcome screen.
    static let welcomeIconSize: CGFloat = 128
    /// Width of the soft glow ellipse behind the Welcome icon.
    static let welcomeGlowWidth: CGFloat = 420
    /// Height of the soft glow ellipse behind the Welcome icon.
    static let welcomeGlowHeight: CGFloat = 380
    /// Opacity of the accent in the glow's centre in light mode (it fades to clear at the ellipse's edge).
    static let welcomeGlowOpacity: Double = 0.16
    /// Opacity of the accent in the glow's centre in dark mode: stronger, so the blue glow reads on navy. The
    /// subtitle over the centre still meets 4.5:1 (contrast guard).
    static let welcomeGlowOpacityDark: Double = 0.19
    /// Where the glow's shoulder stop sits (fraction of the ellipse radius): the glow stays bright around the icon.
    static let welcomeGlowShoulderLocation: Double = 0.45
    /// The glow's opacity at the shoulder stop, as a fraction of its centre opacity.
    static let welcomeGlowShoulderLevel: Double = 0.85
    /// Horizontal padding of the recent projects group inside its column.
    static let recentsHorizontalPadding: CGFloat = 40
    /// Size of a recent project's real folder icon.
    static let recentIconSize: CGFloat = 32
    /// Size of the warning badge on a missing recent project's folder icon.
    static let missingBadgeSize: CGFloat = 14
    /// Point size of the warning glyph inside that badge.
    static let missingBadgeGlyphSize: CGFloat = 8
    /// Opacity of a missing recent project's icon and name (the row is dimmed; "Folder not found" stays full).
    static let missingProjectOpacity: Double = 0.5
    /// Gap between "Open Folder…" and its ⌘O key cap.
    static let keyCapSpacing: CGFloat = 10
    /// Horizontal padding of the ⌘O key cap.
    static let keyCapHorizontalPadding: CGFloat = 7
    /// Vertical padding of the ⌘O key cap.
    static let keyCapVerticalPadding: CGFloat = 3
    /// Opacity of normal, fully visible content.
    static let fullOpacity: Double = 1

    // MARK: Sidebar

    /// Horizontal indent of one tree level (the chevron plus the gap to the icon).
    static let treeIndentPerLevel: CGFloat = 16
    /// Insets of a sidebar list row (tree and changes): no vertical inset, so a row is exactly its 24 / 26 pt
    /// height (the sidebar list's default vertical insets made rows ≈32 pt).
    static let sidebarRowInsets = EdgeInsets()
    /// Width reserved for the disclosure chevron of a tree row (leaf rows keep the same space empty).
    static let treeDisclosureWidth: CGFloat = 12
    /// Width of one tree indent guide line.
    static let treeIndentGuideWidth: CGFloat = 1
    /// Width of the name sheet (New File…, New Folder…, Rename…).
    static let nameSheetWidth: CGFloat = 360

    // MARK: File details

    /// Size of the real icon of the main area's Get Info block (design: 64–96).
    static let fileDetailIconSize: CGFloat = 64
    /// Gap between the Get Info icon and its name / path.
    static let fileDetailIconTitleGap: CGFloat = 16
    /// Gap between the Get Info header (icon, name, path) and its card.
    static let fileDetailCardGap: CGFloat = 24
    /// Corner radius of the Get Info card.
    static let cardCornerRadius: CGFloat = 10
    /// Height of one Get Info card row.
    static let cardRowHeight: CGFloat = 34
    /// Inset of the hairlines between card rows from the card's edges.
    static let cardHairlineInset: CGFloat = 14
    /// Horizontal padding of a card row's key and value.
    static let cardRowHorizontalPadding: CGFloat = 16
    /// Width of the card's key column (keys are left-aligned in it; values start after it).
    static let cardKeyColumnWidth: CGFloat = 92
    /// Point size of an SF Symbol shown in place of a real icon, relative to the icon's box (16 pt row → 13 pt,
    /// the body size the round-1 row symbols had).
    static let symbolToIconScale: CGFloat = 0.8
}
